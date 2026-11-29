# frozen_string_literal: true

require "test_helper"

class OrdersListIntegrationTest < ActionDispatch::IntegrationTest
  test "index lists orders sorted by delivery date" do
    get orders_path
    assert_response :success
    assert_match "ORD-2026-001", response.body
    assert_match "ORD-2026-002", response.body
    assert response.body.index("ORD-2026-001") < response.body.index("ORD-2026-002")
    assert_match "未出荷", response.body
    assert_match "出荷済", response.body
  end

  test "filter by order number, product, recipient, status and date range" do
    get orders_path, params: { order_number: "001" }
    assert_match "ORD-2026-001", response.body
    assert_no_match "ORD-2026-002", response.body

    get orders_path, params: { product_id: products(:two).id }
    assert_match "ORD-2026-002", response.body
    assert_no_match "ORD-2026-001", response.body

    get orders_path, params: { recipient_name: "山田" }
    assert_match "ORD-2026-001", response.body
    assert_match "ORD-2026-003", response.body
    assert_no_match "ORD-2026-002", response.body

    get orders_path, params: { status: "shipped" }
    assert_match "ORD-2026-002", response.body
    assert_no_match "ORD-2026-001", response.body

    get orders_path, params: { delivery_from: "2026-12-02", delivery_to: "2026-12-05" }
    assert_match "ORD-2026-002", response.body
    assert_no_match "ORD-2026-001", response.body
    assert_no_match "ORD-2026-003", response.body
  end

  test "order validations" do
    build = ->(overrides = {}) {
      overrides = overrides.dup
      with_line = overrides.key?(:with_line) ? overrides.delete(:with_line) : true
      order = Order.new({
        order_number: "ORD-X-1",
        recipient_name: "誰か", recipient_address: "どこか", delivery_date: Date.new(2026, 12, 1)
      }.merge(overrides))
      order.order_lines.build(product: products(:one), quantity: 1) if with_line
      order
    }
    assert build.call.valid?
    assert_not build.call(order_number: "ORD-2026-001").valid?
    assert_not build.call(status: "unknown").valid?
    assert_not build.call(delivery_date: nil).valid?
    assert_not build.call(with_line: false).valid?
  end

  test "order line validations" do
    line = OrderLine.new(order: orders(:ord_001), product: products(:two), quantity: 0)
    assert_not line.valid?
    line.quantity = 1
    assert line.valid?
    duplicate = OrderLine.new(order: orders(:ord_001), product: products(:one), quantity: 1)
    assert_not duplicate.valid?
  end
end
