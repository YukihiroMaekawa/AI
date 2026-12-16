# frozen_string_literal: true

require "rails_helper"

# 入庫確定のロット振り分け: 明細ごとの賞味期限で在庫が分かれ、
# 同じ棚・同じ期限は既存ロットへ合算する
RSpec.describe "Inbound::InboundReceiver lots" do
  def build_schedule(number:, lines:)
    schedule = InboundSchedule.new(
      schedule_number: number, supplier: suppliers(:sup_one),
      warehouse: warehouses(:main), scheduled_date: Date.new(2026, 12, 20)
    )
    lines.each { |product, quantity| schedule.inbound_schedule_lines.build(product_variant: product_variant_of(product), quantity: quantity) }
    schedule.save!
    schedule
  end

  it "creates a new lot with a lot number and the expiry date from the line" do
    schedule = build_schedule(number: "INB-LOT-001", lines: [ [ products(:two), 4 ] ])
    line = line_of(schedule, products(:two))

    Inbound::InboundReceiver::Receive.new(schedule).call(
      { line.id => shelves(:a001_001).id },
      { line.id => Date.new(2027, 3, 31) }
    )

    stock = Stock.find_by!(product_variant: product_variants(:two), shelf: shelves(:a001_001),
                           expiry_date: Date.new(2027, 3, 31))
    expect(stock.quantity).to eq(4)
    expect(stock.lot_number).to be_present
    expect(line.reload.expiry_date).to eq(Date.new(2027, 3, 31))
  end

  it "merges into the existing lot when product, shelf and expiry date match" do
    existing = Stock.create!(product_variant: product_variants(:two), shelf: shelves(:a001_001), quantity: 3,
                             expiry_date: Date.new(2027, 3, 31))
    schedule = build_schedule(number: "INB-LOT-002", lines: [ [ products(:two), 4 ] ])
    line = line_of(schedule, products(:two))

    Inbound::InboundReceiver::Receive.new(schedule).call(
      { line.id => shelves(:a001_001).id },
      { line.id => Date.new(2027, 3, 31) }
    )

    expect(existing.reload.quantity).to eq(7)
    expect(Stock.where(product_variant: product_variants(:two), shelf: shelves(:a001_001)).count).to eq(1)
  end

  it "creates separate lots for different expiry dates on the same shelf" do
    schedule = build_schedule(number: "INB-LOT-003", lines: [ [ products(:two), 4 ] ])
    line = line_of(schedule, products(:two))
    Inbound::InboundReceiver::Receive.new(schedule).call(
      { line.id => shelves(:a001_001).id },
      { line.id => Date.new(2027, 3, 31) }
    )

    schedule2 = build_schedule(number: "INB-LOT-004", lines: [ [ products(:two), 6 ] ])
    line2 = line_of(schedule2, products(:two))
    Inbound::InboundReceiver::Receive.new(schedule2).call(
      { line2.id => shelves(:a001_001).id },
      { line2.id => Date.new(2027, 6, 30) }
    )

    lots = Stock.where(product_variant: product_variants(:two), shelf: shelves(:a001_001)).order(:expiry_date)
    expect(lots.map { |s| [ s.expiry_date, s.quantity ] })
      .to eq([ [ Date.new(2027, 3, 31), 4 ], [ Date.new(2027, 6, 30), 6 ] ])
    expect(lots.map(&:lot_number).uniq.count).to eq(2)
  end

  it "receiving without an expiry date merges into the no-expiry lot" do
    schedule = build_schedule(number: "INB-LOT-005", lines: [ [ products(:one), 5 ] ])
    line = line_of(schedule, products(:one))

    Inbound::InboundReceiver::Receive.new(schedule).call(line.id => shelves(:a001_001).id)

    stock = Stock.find_by!(product_variant: product_variants(:one), shelf: shelves(:a001_001), expiry_date: nil)
    expect(stock.quantity).to eq(15)
    expect(line.reload.expiry_date).to be_nil
  end

  it "cancellation subtracts from the lot that received the goods and clears the line expiry" do
    schedule = build_schedule(number: "INB-LOT-006", lines: [ [ products(:two), 4 ] ])
    line = line_of(schedule, products(:two))
    Inbound::InboundReceiver::Receive.new(schedule).call(
      { line.id => shelves(:a001_001).id },
      { line.id => Date.new(2027, 3, 31) }
    )
    lot = Stock.find_by!(product_variant: product_variants(:two), shelf: shelves(:a001_001),
                         expiry_date: Date.new(2027, 3, 31))
    no_expiry = Stock.create!(product_variant: product_variants(:two), shelf: shelves(:a001_001), quantity: 9)

    Inbound::InboundReceiver::Cancel.new(schedule.reload).call

    expect(lot.reload.quantity).to eq(0)
    expect(no_expiry.reload.quantity).to eq(9)
    expect(line.reload.expiry_date).to be_nil
    expect(schedule.reload).to be_pending
  end

  it "receiving with a past expiry date reflects the expired quantity immediately" do
    travel_to Date.new(2026, 12, 10) do
      existing = Stock.create!(product_variant: product_variants(:two), shelf: shelves(:a001_001), quantity: 3,
                               expiry_date: Date.new(2026, 12, 9), expired_quantity: 3)
      schedule = build_schedule(number: "INB-LOT-007", lines: [ [ products(:two), 4 ] ])
      line = line_of(schedule, products(:two))

      Inbound::InboundReceiver::Receive.new(schedule).call(
        { line.id => shelves(:a001_001).id },
        { line.id => Date.new(2026, 12, 9) }
      )

      expect(existing.reload.quantity).to eq(7)
      expect(existing.expired_quantity).to eq(7)
      expect(existing.allocatable_quantity).to eq(0)

      # 入庫取消でも期限切れ数は残数に追随する
      Inbound::InboundReceiver::Cancel.new(schedule.reload).call
      expect(existing.reload.quantity).to eq(3)
      expect(existing.expired_quantity).to eq(3)
    end
  end
end
