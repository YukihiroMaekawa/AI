# frozen_string_literal: true

require "rails_helper"

# 入庫確定・入庫取消: 予定単位で全明細を一括処理し、棚在庫へ加算・差引する
RSpec.describe Inbound::InboundReceiver do
  # 明細つきの入庫予定を作る。lines は [[product, quantity], ...]
  def build_schedule(number:, warehouse: warehouses(:main), lines:)
    schedule = InboundSchedule.new(
      schedule_number: number, supplier: suppliers(:sup_one),
      warehouse: warehouse, scheduled_date: Date.new(2026, 12, 20)
    )
    lines.each { |product, quantity| schedule.inbound_schedule_lines.build(product_variant: product_variant_of(product), quantity: quantity) }
    schedule.save!
    schedule
  end

  describe "#receive!" do
    it "adds quantities to existing stocks and marks the schedule received" do
      schedule = build_schedule(number: "INB-R-001", lines: [ [ products(:one), 5 ], [ products(:two), 3 ] ])
      stock_one = Stock.find_by!(product_variant: product_variants(:one), shelf: shelves(:a001_001))
      stock_two = Stock.find_by!(product_variant: product_variants(:two), shelf: shelves(:a002_001))

      Inbound::InboundReceiver::Receive.new(schedule).call(
        line_of(schedule, products(:one)).id => shelves(:a001_001).id,
        line_of(schedule, products(:two)).id => shelves(:a002_001).id
      )

      expect(stock_one.reload.quantity).to eq(15)
      expect(stock_two.reload.quantity).to eq(8)
      expect(schedule.reload).to be_received
      line = line_of(schedule.reload, products(:one))
      expect(line.shelf).to eq(shelves(:a001_001))
      expect(line.received_at).to be_present
    end

    it "creates a stock record when the shelf has none for the product" do
      schedule = build_schedule(number: "INB-R-002", lines: [ [ products(:two), 4 ] ])
      expect(Stock.find_by(product_variant: product_variants(:two), shelf: shelves(:a001_001))).to be_nil

      Inbound::InboundReceiver::Receive.new(schedule).call(
        line_of(schedule, products(:two)).id => shelves(:a001_001).id
      )

      stock = Stock.find_by!(product_variant: product_variants(:two), shelf: shelves(:a001_001))
      expect(stock.quantity).to eq(4)
    end

    it "syncs the product stock aggregate for the warehouse" do
      schedule = build_schedule(number: "INB-R-003", lines: [ [ products(:one), 5 ] ])

      Inbound::InboundReceiver::Receive.new(schedule).call(
        line_of(schedule, products(:one)).id => shelves(:a001_002).id
      )

      aggregate = ProductVariantStock.find_by!(product_variant: product_variants(:one), warehouse: warehouses(:main))
      # 棚 a001_001 の10個 + 棚 a001_002 の20個 + 今回入庫の5個
      expect(aggregate.quantity).to eq(35)
    end

    it "accepts string keys in the shelf assignment hash" do
      schedule = build_schedule(number: "INB-R-004", lines: [ [ products(:one), 2 ] ])
      line = line_of(schedule, products(:one))

      Inbound::InboundReceiver::Receive.new(schedule).call(line.id.to_s => shelves(:a001_001).id.to_s)

      expect(schedule.reload).to be_received
    end

    it "rejects a shelf that belongs to another warehouse" do
      sub_location = Location.create!(warehouse: warehouses(:sub), code: "B001", name: "サブロケ")
      sub_shelf = Shelf.create!(location: sub_location, code: "001", name: "サブ棚")
      schedule = build_schedule(number: "INB-R-005", lines: [ [ products(:one), 5 ] ])
      stock_one = Stock.find_by!(product_variant: product_variants(:one), shelf: shelves(:a001_001))

      expect {
        Inbound::InboundReceiver::Receive.new(schedule).call(line_of(schedule, products(:one)).id => sub_shelf.id)
      }.to raise_error(Inbound::InboundReceiver::ShelfOutOfWarehouse, /倉庫/)

      expect(schedule.reload).to be_pending
      expect(stock_one.reload.quantity).to eq(10)
      expect(Stock.find_by(product_variant: product_variants(:one), shelf: sub_shelf)).to be_nil
    end

    it "rejects a missing shelf assignment" do
      schedule = build_schedule(number: "INB-R-006", lines: [ [ products(:one), 5 ] ])

      expect {
        Inbound::InboundReceiver::Receive.new(schedule).call({})
      }.to raise_error(Inbound::InboundReceiver::ShelfNotSpecified, /SKU-001/)

      expect(schedule.reload).to be_pending
    end

    it "rejects a schedule that is already received" do
      expect {
        Inbound::InboundReceiver::Receive.new(inbound_schedules(:inb_002)).call({})
      }.to raise_error(Inbound::InboundReceiver::InvalidStatus)
    end

    it "rolls back all stock additions when the final status update fails" do
      schedule = build_schedule(number: "INB-R-007", lines: [ [ products(:one), 5 ], [ products(:two), 3 ] ])
      stock_one = Stock.find_by!(product_variant: product_variants(:one), shelf: shelves(:a001_001))
      stock_two = Stock.find_by!(product_variant: product_variants(:two), shelf: shelves(:a002_001))
      # 最後のステータス更新で失敗させ、全明細の加算が巻き戻ることを確認する。
      # 入庫予定番号を既存と重複させ、検証で実失敗させる
      # （在庫はC2対象のため、モックではなく実検証で状態検証する）
      other = build_schedule(number: "INB-R-008", lines: [ [ products(:one), 1 ] ])
      schedule.schedule_number = other.schedule_number

      expect {
        Inbound::InboundReceiver::Receive.new(schedule).call(
          line_of(schedule, products(:one)).id => shelves(:a001_001).id,
          line_of(schedule, products(:two)).id => shelves(:a002_001).id
        )
      }.to raise_error(ActiveRecord::RecordInvalid)

      expect(stock_one.reload.quantity).to eq(10)
      expect(stock_two.reload.quantity).to eq(5)
      expect(schedule.reload).to be_pending
      expect(line_of(schedule, products(:one)).shelf_id).to be_nil
      expect(line_of(schedule, products(:one)).received_at).to be_nil
    end
  end

  describe "#cancel!" do
    it "subtracts the received quantities, clears the lines and returns to pending" do
      schedule = build_schedule(number: "INB-C-001", lines: [ [ products(:one), 5 ] ])
      Inbound::InboundReceiver::Receive.new(schedule).call(
        line_of(schedule, products(:one)).id => shelves(:a001_001).id
      )
      stock = Stock.find_by!(product_variant: product_variants(:one), shelf: shelves(:a001_001))
      expect(stock.quantity).to eq(15)

      Inbound::InboundReceiver::Cancel.new(schedule.reload).call

      expect(stock.reload.quantity).to eq(10)
      expect(schedule.reload).to be_pending
      line = line_of(schedule, products(:one))
      expect(line.shelf_id).to be_nil
      expect(line.received_at).to be_nil
      aggregate = ProductVariantStock.find_by!(product_variant: product_variants(:one), warehouse: warehouses(:main))
      expect(aggregate.quantity).to eq(30)
    end

    it "is blocked when the received quantity is already allocated" do
      schedule = build_schedule(number: "INB-C-002", lines: [ [ products(:one), 7 ] ])
      Inbound::InboundReceiver::Receive.new(schedule).call(
        line_of(schedule, products(:one)).id => shelves(:a001_001).id
      )
      stock = Stock.find_by!(product_variant: product_variants(:one), shelf: shelves(:a001_001))
      # 在庫17個のうち15個が引当済み → 差し引けるのは2個で入庫分7個に足りない
      stock.update!(allocated_quantity: 15)

      error = nil
      begin
        Inbound::InboundReceiver::Cancel.new(schedule.reload).call
      rescue Inbound::InboundReceiver::CancellationBlocked => e
        error = e
      end

      expect(error).to be_present
      expect(error.reasons.join).to include("SKU-001")
      expect(error.reasons.join).to include("棚001")
      expect(error.message).to include("入庫分7")
      expect(stock.reload.quantity).to eq(17)
      expect(schedule.reload).to be_received
    end

    it "is blocked when part of the received quantity was already shipped out" do
      schedule = build_schedule(number: "INB-C-003", lines: [ [ products(:one), 7 ] ])
      Inbound::InboundReceiver::Receive.new(schedule).call(
        line_of(schedule, products(:one)).id => shelves(:a001_001).id
      )
      stock = Stock.find_by!(product_variant: product_variants(:one), shelf: shelves(:a001_001))
      # 出庫で在庫が17個から6個まで減り、入庫分7個を差し引けなくなった状態
      stock.update!(quantity: 6)

      expect {
        Inbound::InboundReceiver::Cancel.new(schedule.reload).call
      }.to raise_error(Inbound::InboundReceiver::CancellationBlocked, /入庫分7/)

      expect(stock.reload.quantity).to eq(6)
      expect(schedule.reload).to be_received
    end

    it "does not subtract any line when another line is blocked" do
      schedule = build_schedule(number: "INB-C-004", lines: [ [ products(:one), 5 ], [ products(:two), 3 ] ])
      Inbound::InboundReceiver::Receive.new(schedule).call(
        line_of(schedule, products(:one)).id => shelves(:a001_001).id,
        line_of(schedule, products(:two)).id => shelves(:a002_001).id
      )
      stock_one = Stock.find_by!(product_variant: product_variants(:one), shelf: shelves(:a001_001))
      stock_two = Stock.find_by!(product_variant: product_variants(:two), shelf: shelves(:a002_001))
      stock_two.update!(quantity: 6, allocated_quantity: 4)

      expect {
        Inbound::InboundReceiver::Cancel.new(schedule.reload).call
      }.to raise_error(Inbound::InboundReceiver::CancellationBlocked)

      expect(stock_one.reload.quantity).to eq(15)
      expect(stock_two.reload.quantity).to eq(6)
      expect(schedule.reload).to be_received
    end

    it "rejects a schedule that is still pending" do
      schedule = build_schedule(number: "INB-C-005", lines: [ [ products(:one), 5 ] ])

      expect {
        Inbound::InboundReceiver::Cancel.new(schedule).call
      }.to raise_error(Inbound::InboundReceiver::InvalidStatus)
    end
  end
end
