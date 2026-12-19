# frozen_string_literal: true

require "rails_helper"

# 在庫移動台帳（C2）: 在庫数量が変わる全経路（入庫・入庫取消・出庫・
# 返品戻し・廃棄・棚移動・在庫登録・在庫調整）で台帳に1行ずつ記録され、
# 失敗した操作では台帳も在庫も変わらないことを固定する。
# 引当・引当取消・期限切れ数の再計算は数量そのものが変わらないため記録しない。
RSpec.describe "Stock movement ledger combinations" do
  def movements_for(sku)
    StockMovement.where(sku: sku).order(:id)
  end

  def build_schedule(number:, lines:)
    schedule = InboundSchedule.new(
      schedule_number: number, supplier: suppliers(:sup_one),
      warehouse: warehouses(:main), scheduled_date: Date.new(2026, 12, 20)
    )
    lines.each do |product, quantity|
      schedule.inbound_schedule_lines.build(product_variant: product_variant_of(product),
                                            quantity: quantity)
    end
    schedule.save!
    schedule
  end

  it "records inbound receiving and its cancellation" do
    schedule = build_schedule(number: "INB-MOV-001", lines: [ [ products(:one), 5 ] ])
    line = line_of(schedule, products(:one))

    Inbound::InboundReceiver::Receive.new(schedule).call(line.id => shelves(:a001_001).id)

    movement = movements_for(product_variants(:one).sku).last
    expect(movement.kind).to eq("inbound")
    expect(movement.quantity_delta).to eq(5)
    expect(movement.quantity_after).to eq(15)
    expect(movement.shelf).to eq(shelves(:a001_001))
    expect(movement.lot_number).to eq(stocks(:a_001).reload.lot_number)
    expect(movement.reference_label).to eq("入庫予定 INB-MOV-001")

    Inbound::InboundReceiver::Cancel.new(schedule.reload).call

    movement = movements_for(product_variants(:one).sku).last
    expect(movement.kind).to eq("inbound_cancellation")
    expect(movement.quantity_delta).to eq(-5)
    expect(movement.quantity_after).to eq(10)
  end

  it "records shipment and return restock per stock lot" do
    order = create_packed_order(order_number: "ORD-MOV-001", product: products(:one),
                                quantity: 25, inspect: true)
    box = order.shipment_boxes.first

    Shipping::BoxShipper.new(box).call

    shipped = StockMovement.where(kind: "shipment").order(:id)
    expect(shipped.map { |m| [ m.quantity_delta, m.quantity_after ] }.sort)
      .to eq([ [ -15, 5 ], [ -10, 0 ] ])
    expect(shipped.map(&:reference_label).uniq).to eq([ "伝票 #{box.slip_number}" ])

    record = ShipmentReturn.create!(shipment_box: box, return_reason: return_reasons(:defective))
    Shipping::ReturnRestocker.new(record).call

    restocked = StockMovement.where(kind: "return_restock").order(:id)
    expect(restocked.map { |m| [ m.quantity_delta, m.quantity_after ] }.sort)
      .to eq([ [ 10, 10 ], [ 15, 20 ] ])
  end

  it "records disposal with the disposal reason" do
    data = create_stocked_product(code: "SKU-MOV-DSP", quantity: 10)

    Inventory::StockDisposer.new(data[:stock]).call(reason: disposal_reasons(:damaged), quantity: 4)

    movement = movements_for("SKU-MOV-DSP").last
    expect(movement.kind).to eq("disposal")
    expect(movement.quantity_delta).to eq(-4)
    expect(movement.quantity_after).to eq(6)
    expect(movement.reference_label).to eq("廃棄理由 破損")
  end

  it "records both sides of a stock transfer" do
    data = create_stocked_product(code: "SKU-MOV-TRF", quantity: 10)
    destination = Shelf.create!(location: data[:location], code: "MOV-DEST", name: "移動先棚")

    Inventory::StockTransfer.new(data[:stock]).call(destination_shelf: destination, quantity: 3)

    movements = movements_for("SKU-MOV-TRF").last(2)
    expect(movements.map(&:kind)).to eq(%w[transfer_out transfer_in])
    expect(movements.map(&:quantity_delta)).to eq([ -3, 3 ])
    expect(movements.map(&:quantity_after)).to eq([ 7, 3 ])
    expect(movements.first.shelf).to eq(data[:shelf])
    expect(movements.last.shelf).to eq(destination)
  end

  it "records manual registration through add_to_lot! as registration by default" do
    variant = create_product(code: "SKU-MOV-REG")

    stock = Stock.add_to_lot!(product_variant_id: variant.id, shelf_id: shelves(:a001_001).id,
                              expiry_date: nil, quantity: 8)

    movement = movements_for("SKU-MOV-REG").last
    expect(movement.kind).to eq("registration")
    expect(movement.quantity_delta).to eq(8)
    expect(movement.quantity_after).to eq(8)
    expect(movement.lot_number).to eq(stock.lot_number)
  end

  it "does not record allocation, release, or expired quantity refresh" do
    data = create_stocked_product(code: "SKU-MOV-ALLOC", quantity: 10)
    order = create_order_with_line(order_number: "ORD-MOV-ALLOC", product: data[:product],
                                   quantity: 3)

    Orders::OrderAllocator::Allocate.new(order, warehouse: data[:warehouse]).call
    Orders::OrderAllocator::Release.new(order.reload).call
    data[:stock].update!(expiry_date: Date.current - 1)
    Inventory::ExpiredStockRefresher.call

    expect(movements_for("SKU-MOV-ALLOC")).to be_empty
    expect(data[:stock].reload.quantity).to eq(10)
  end

  it "rolls back the movement when the stock change fails" do
    data = create_stocked_product(code: "SKU-MOV-FAIL", quantity: 5)

    expect {
      Inventory::StockDisposer.new(data[:stock]).call(reason: disposal_reasons(:damaged), quantity: 6)
    }.to raise_error(Inventory::StockDisposer::ExceedsDisposable)

    expect(movements_for("SKU-MOV-FAIL")).to be_empty
    expect(data[:stock].reload.quantity).to eq(5)
  end

  it "filters by code, kind, and date range" do
    variant = create_product(code: "SKU-MOV-FLT")
    Stock.add_to_lot!(product_variant_id: variant.id, shelf_id: shelves(:a001_001).id,
                      expiry_date: nil, quantity: 8)
    StockMovement.last.update!(created_at: Time.zone.local(2026, 12, 1, 10, 0))

    expect(StockMovement.filtered(code: "MOV-FLT").count).to eq(1)
    expect(StockMovement.filtered(code: "存在しない").count).to eq(0)
    expect(StockMovement.filtered(kind: "registration").count).to eq(1)
    expect(StockMovement.filtered(kind: "shipment").count).to eq(0)
    expect(StockMovement.filtered(kind: "不正な種別").count).to eq(1)
    expect(StockMovement.filtered(date_from: "2026-12-01", date_to: "2026-12-01").count).to eq(1)
    expect(StockMovement.filtered(date_from: "2026-12-02").count).to eq(0)
    expect(StockMovement.filtered(date_from: "不正な日付").count).to eq(1)
  end

  it "keeps the snapshot readable after the stock row is destroyed" do
    variant = create_product(code: "SKU-MOV-DEL")
    stock = Stock.add_to_lot!(product_variant_id: variant.id, shelf_id: shelves(:a001_001).id,
                              expiry_date: nil, quantity: 8)
    stock.destroy!

    movement = movements_for("SKU-MOV-DEL").last
    expect(movement.sku).to eq("SKU-MOV-DEL")
    expect(movement.shelf_label).to be_present
    expect(movement.lot_number).to be_present
  end
end
