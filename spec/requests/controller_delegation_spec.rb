# frozen_string_literal: true

require "rails_helper"

# コントローラ→サービス委譲の検証（ロンドン派、テスト点検6）。
# 代表的な入口だけを対象に、コントローラが正しい引数でサービスへ委譲し、
# サービスの例外を画面のエラー応答へ変換することを検証する。
# サービス自体の振る舞い（在庫・金額の状態検証）は各サービスspecと
# 既存のリクエストspecが担保するため、ここではサービスをダブルで止める。
RSpec.describe "Controller delegation" do
  # サービスクラスの .new を検証付きダブルへ差し替える
  def stub_service(klass, **methods)
    service = instance_double(klass, **methods)
    allow(klass).to receive(:new).and_return(service)
    service
  end

  it "allocation delegates to Orders::OrderAllocator::Allocate with the order and selected warehouse" do
    order = create_order_with_line(order_number: "ORD-DEL-001", product: products(:one), quantity: 1)
    allocator = stub_service(Orders::OrderAllocator::Allocate, call: true)

    post order_allocation_path(order), params: { warehouse_id: warehouses(:main).id }

    expect(Orders::OrderAllocator::Allocate).to have_received(:new)
      .with(order, warehouse: warehouses(:main))
    expect(allocator).to have_received(:call)
    expect(response).to redirect_to(orders_path)
  end

  it "allocation converts allocator errors into an inertia error redirect" do
    order = create_order_with_line(order_number: "ORD-DEL-002", product: products(:one), quantity: 1)
    allocator = instance_double(Orders::OrderAllocator::Allocate)
    allow(Orders::OrderAllocator::Allocate).to receive(:new).and_return(allocator)
    allow(allocator).to receive(:call)
      .and_raise(Orders::OrderAllocator::InsufficientStock.new(required: 5, available: 1))

    post order_allocation_path(order)

    expect(response).to redirect_to(order_allocation_path(order))
  end

  it "packing delegates to Shipping::BoxPacker with the order" do
    order = create_order_with_line(order_number: "ORD-DEL-003", product: products(:one), quantity: 1)
    packer = stub_service(Shipping::BoxPacker, call: true)

    post pack_packing_path(order)

    expect(Shipping::BoxPacker).to have_received(:new).with(order)
    expect(packer).to have_received(:call)
    expect(response).to redirect_to(packings_path)
  end

  it "shipping delegates to Shipping::BoxShipper with the box" do
    order = create_packed_order(order_number: "ORD-DEL-004", product: products(:one),
                                quantity: 1, inspect: true)
    box = order.shipment_boxes.sole
    shipper = stub_service(Shipping::BoxShipper, call: true)

    post ship_shipment_box_path(box)

    expect(Shipping::BoxShipper).to have_received(:new).with(box)
    expect(shipper).to have_received(:call)
    expect(response).to redirect_to(shipments_path)
  end

  it "inbound receiving delegates shelf and expiry assignments per line to Inbound::InboundReceiver::Receive" do
    schedule = inbound_schedules(:inb_001)
    line_one = schedule.inbound_schedule_lines.find_by!(product_variant: product_variants(:one))
    line_two = schedule.inbound_schedule_lines.find_by!(product_variant: product_variants(:two))
    receiver = stub_service(Inbound::InboundReceiver::Receive, call: true)

    post inbound_schedule_receiving_path(schedule), params: {
      lines: [
        { id: line_one.id, shelf_id: shelves(:a001_001).id, expiry_date: "2027-03-31" },
        { id: line_two.id, shelf_id: shelves(:a002_001).id }
      ]
    }

    expect(Inbound::InboundReceiver::Receive).to have_received(:new).with(schedule)
    expect(receiver).to have_received(:call).with(
      { line_one.id => shelves(:a001_001).id, line_two.id => shelves(:a002_001).id },
      { line_one.id => Date.new(2027, 3, 31), line_two.id => nil }
    )
    expect(response).to redirect_to(inbound_schedules_path)
  end

  it "return restock delegates to Shipping::ReturnRestocker with the return record" do
    order = create_packed_order(order_number: "ORD-DEL-005", product: products(:one),
                                quantity: 1, inspect: true)
    box = order.shipment_boxes.sole
    Shipping::BoxShipper.new(box).call
    record = ShipmentReturn.create!(shipment_box: box, return_reason: return_reasons(:defective))
    restocker = stub_service(Shipping::ReturnRestocker, call: true)

    post restock_shipment_return_path(record)

    expect(Shipping::ReturnRestocker).to have_received(:new).with(record)
    expect(restocker).to have_received(:call)
    expect(response).to redirect_to(shipment_returns_path)
  end

  it "customer mail delegates batch start to BatchStarter with campaign input" do
    # コントローラは campaign.update!(batch_run: batch) するため、
    # ダブルではなく実在する BatchRun を返す
    real_batch = BatchRun.create!(kind: "customer_mail", total_count: 1, input: {})
    allow(BatchStarter).to receive(:call).and_return(real_batch)

    post customer_mails_path, params: {
      subject: "お得なお知らせ", body: "セール開催中です",
      customer_ids: [ customers(:cus_one).id ]
    }

    campaign = CustomerMailCampaign.last
    expect(BatchStarter).to have_received(:call).with(
      kind: "customer_mail", job: CustomerMailJob,
      total_count: 1, input: { customer_mail_campaign_id: campaign.id }
    )
    expect(response).to redirect_to(customer_mail_path(campaign))
  end
end
