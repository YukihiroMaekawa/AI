# frozen_string_literal: true

require "rails_helper"

RSpec.describe "Delivery slips" do
  def packed_order
    create_packed_order(
      order_number: "ORD-SLIP-001", product: products(:one), quantity: 25,
      recipient_name: "伝票太郎", recipient_address: "東京都千代田区1-1-1",
      recipient_phone: "090-0000-0000", delivery_date: Date.new(2026, 12, 20),
      status: "pending", carrier: "sagawa"
    )
  end

  it "packing assigns a slip number to each box" do
    order = packed_order
    expect(order.carrier_label).to eq("佐川急便")
    box = order.shipment_boxes.first
    expect(box.slip_number).to match(/\ADSP-\d{8}-\d{6}-01\z/)
  end

  it "slip page shows order, slip number, carrier, recipient and lines with QR" do
    order = packed_order
    box = order.shipment_boxes.first
    get delivery_slip_shipment_box_path(box)
    expect(response).to have_http_status(:success)
    expect(response.body).to include(box.slip_number)
    expect(response.body).to include("ORD-SLIP-001")
    expect(response.body).to include("佐川急便")
    expect(response.body).to include("伝票太郎")
    expect(response.body).to include("商品A")
    expect(response.body).to include("qr_svg")
    expect(response.body).to include('"component":"orders/delivery_slip"')
  end

  it "slip page carries the variant label (color and size) per line" do
    variant = create_product(code: "VAR-LBL-SLIP", name: "洋服", color: "白", size: "100",
                             volume_rate: 20)
    create_stocked_product(code: variant.sku, quantity: 10,
                           shelf: shelves(:a001_001), product: variant)
    order = create_packed_order(
      order_number: "ORD-SLIP-LBL", product: variant, quantity: 2,
      recipient_name: "伝票太郎", recipient_address: "東京都千代田区1-1-1",
      recipient_phone: "090-0000-0000", delivery_date: Date.new(2026, 12, 20),
      status: "pending", carrier: "sagawa"
    )

    get delivery_slip_shipment_box_path(order.shipment_boxes.first)

    expect(response).to have_http_status(:success)
    expect(response.body).to include('"variant_label":"白 100"')
  end

  it "pdf download returns a PDF file" do
    order = packed_order
    box = order.shipment_boxes.first
    get delivery_slip_pdf_shipment_box_path(box)
    expect(response).to have_http_status(:success)
    expect(response.media_type).to eq("application/pdf")
    expect(response.body.start_with?("%PDF")).to be_truthy, "response should be a PDF"
    expect(response.body.bytesize).to be > 10_000
  end

  it "slip is not available before packing" do
    order = orders(:ord_001) # pending
    box = ShipmentBox.create!(order: order, sequence: 1, delivery_type: "normal",
                                       slip_number: "DSP-TEST-01", status: "packed",
                                       packing_run: PackingRun.create!)
    get delivery_slip_shipment_box_path(box)
    expect(response).to redirect_to(packings_path)
    follow_redirect!
    expect(response.body).to include("配送伝票は箱割り済みの注文のみ表示できます")
  end

  it "carrier defaults to Yamato when not set" do
    order = orders(:ord_001)
    expect(order.carrier_label).to eq("ヤマト運輸")
    order.carrier = "unknown"
    expect(order.valid?).to be_falsey
  end
end
