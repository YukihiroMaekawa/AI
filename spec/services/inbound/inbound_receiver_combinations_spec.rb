# frozen_string_literal: true

require "rails_helper"

# 入庫取消の複合条件（C2相当）: 取消可否の境界（差引可能数 = 入庫数量）と、
# 取消を妨げる理由（棚未記録／在庫なし／数量不足）の組み合わせを固定する。
# 基本の検証は inbound_receiver_spec / inbound_receiver_lots_spec が担う。
RSpec.describe "Inbound::InboundReceiver combinations" do
  def build_schedule(number:, lines:)
    schedule = InboundSchedule.new(
      schedule_number: number, supplier: suppliers(:sup_one),
      warehouse: warehouses(:main), scheduled_date: Date.new(2026, 12, 20)
    )
    lines.each { |product, quantity| schedule.inbound_schedule_lines.build(product_variant: product_variant_of(product), quantity: quantity) }
    schedule.save!
    schedule
  end

  def receive(schedule, assignments)
    Inbound::InboundReceiver::Receive.new(schedule).call(
      assignments.to_h { |product, shelf| [ line_of(schedule, product).id, shelf.id ] }
    )
    schedule.reload
  end

  it "cancels when the drawable quantity exactly equals the received quantity (boundary)" do
    schedule = build_schedule(number: "INB-CC-001", lines: [ [ products(:one), 7 ] ])
    receive(schedule, [ [ products(:one), shelves(:a001_001) ] ])
    stock = Stock.find_by!(product_variant: product_variants(:one), shelf: shelves(:a001_001))
    expect(stock.quantity).to eq(17)
    # 在庫数17 − 引当済み数10 = 7 が入庫分7とちょうど一致する（未満ではないので取消可）
    stock.update!(allocated_quantity: 10)

    Inbound::InboundReceiver::Cancel.new(schedule).call

    expect(stock.reload.quantity).to eq(10)
    expect(schedule.reload).to be_pending
  end

  it "is blocked with a reason when the received shelf was not recorded on the line" do
    schedule = build_schedule(number: "INB-CC-002", lines: [ [ products(:one), 5 ] ])
    receive(schedule, [ [ products(:one), shelves(:a001_001) ] ])
    line_of(schedule, products(:one)).update_columns(shelf_id: nil)
    stock = Stock.find_by!(product_variant: product_variants(:one), shelf: shelves(:a001_001))

    error = nil
    begin
      Inbound::InboundReceiver::Cancel.new(schedule).call
    rescue Inbound::InboundReceiver::CancellationBlocked => e
      error = e
    end

    expect(error).to be_present
    expect(error.reasons.size).to eq(1)
    expect(error.reasons.first).to include("入庫先の棚が記録されていない")
    expect(stock.reload.quantity).to eq(15)
    expect(schedule.reload).to be_received
  end

  it "is blocked with a reason when the received stock record no longer exists" do
    schedule = build_schedule(number: "INB-CC-003", lines: [ [ products(:two), 4 ] ])
    receive(schedule, [ [ products(:two), shelves(:a001_001) ] ])
    stock = Stock.find_by!(product_variant: product_variants(:two), shelf: shelves(:a001_001))
    stock.destroy!

    error = nil
    begin
      Inbound::InboundReceiver::Cancel.new(schedule).call
    rescue Inbound::InboundReceiver::CancellationBlocked => e
      error = e
    end

    expect(error).to be_present
    expect(error.reasons.size).to eq(1)
    expect(error.reasons.first).to include("在庫が存在しない")
    expect(schedule.reload).to be_received
  end

  it "collects reasons for every blocked line and subtracts nothing" do
    schedule = build_schedule(number: "INB-CC-004",
                              lines: [ [ products(:one), 5 ], [ products(:two), 3 ] ])
    receive(schedule, [ [ products(:one), shelves(:a001_001) ], [ products(:two), shelves(:a002_001) ] ])
    stock_one = Stock.find_by!(product_variant: product_variants(:one), shelf: shelves(:a001_001))
    stock_one.update!(allocated_quantity: 15) # 15 - 15 = 0 < 入庫分5（数量不足）
    line_of(schedule, products(:two)).update_columns(shelf_id: nil) # 棚未記録

    error = nil
    begin
      Inbound::InboundReceiver::Cancel.new(schedule).call
    rescue Inbound::InboundReceiver::CancellationBlocked => e
      error = e
    end

    expect(error).to be_present
    expect(error.reasons.size).to eq(2)
    expect(error.reasons.join).to include("入庫分5")
    expect(error.reasons.join).to include("入庫先の棚が記録されていない")
    expect(stock_one.reload.quantity).to eq(15)
    expect(schedule.reload).to be_received
  end

  it "accepts string keys in the expiry date assignment hash" do
    schedule = build_schedule(number: "INB-CC-005", lines: [ [ products(:two), 4 ] ])
    line = line_of(schedule, products(:two))

    Inbound::InboundReceiver::Receive.new(schedule).call(
      { line.id => shelves(:a001_001).id },
      { line.id.to_s => Date.new(2027, 3, 31) }
    )

    expect(line.reload.expiry_date).to eq(Date.new(2027, 3, 31))
    stock = Stock.find_by!(product_variant: product_variants(:two), shelf: shelves(:a001_001),
                           expiry_date: Date.new(2027, 3, 31))
    expect(stock.quantity).to eq(4)
  end
end
