# frozen_string_literal: true

require "test_helper"

class DeliverySlipsIntegrationTest < ActionDispatch::IntegrationTest
  def packed_order
    order = create_order_with_line(
      order_number: "ORD-SLIP-001", product: products(:one), quantity: 25,
      recipient_name: "伝票太郎", recipient_address: "東京都千代田区1-1-1",
      recipient_phone: "090-0000-0000", delivery_date: Date.new(2026, 12, 20),
      status: "pending", carrier: "sagawa"
    )
    OrderAllocator.new(order, warehouse: warehouses(:main)).allocate!
    BoxPacker.new(order.reload).pack!
    order.reload
  end

  test "allocation generates a slip number and packing adds box slip numbers" do
    order = packed_order
    assert_match(/\ADSP-\d{8}-\d{6}\z/, order.slip_number)
    assert_equal "佐川急便", order.carrier_label
    box = order.shipment_boxes.first
    assert_equal "#{order.slip_number}-01", box.slip_number
  end

  test "slip page shows order, slip number, carrier, recipient and lines with QR" do
    order = packed_order
    box = order.shipment_boxes.first
    get delivery_slip_shipment_box_path(box)
    assert_response :success
    assert_match box.slip_number, response.body
    assert_match "ORD-SLIP-001", response.body
    assert_match "佐川急便", response.body
    assert_match "伝票太郎", response.body
    assert_match "商品A", response.body
    assert_match "qr_svg", response.body
    assert_match '"component":"orders/delivery_slip"', response.body
  end

  test "pdf download returns a PDF file" do
    order = packed_order
    box = order.shipment_boxes.first
    get delivery_slip_pdf_shipment_box_path(box)
    assert_response :success
    assert_equal "application/pdf", response.media_type
    assert response.body.start_with?("%PDF"), "response should be a PDF"
    assert response.body.bytesize > 10_000
  end

  test "slip is not available before packing" do
    order = orders(:ord_001) # pending
    box = order.shipment_boxes.create!(sequence: 1, delivery_type: "normal",
                                       slip_number: "DSP-TEST-01", status: "packed",
                                       packing_run: PackingRun.create!)
    get delivery_slip_shipment_box_path(box)
    assert_redirected_to packings_path
  end

  test "carrier defaults to Yamato when not set" do
    order = orders(:ord_001)
    assert_equal "ヤマト運輸", order.carrier_label
    order.carrier = "unknown"
    assert_not order.valid?
  end
end
