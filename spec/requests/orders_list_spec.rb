# frozen_string_literal: true

require "rails_helper"

RSpec.describe "Orders list" do
  it "index lists orders sorted by delivery date" do
    get orders_path
    expect(response).to have_http_status(:success)
    expect(response.body).to include("ORD-2026-001")
    expect(response.body).to include("ORD-2026-002")
    expect(response.body.index("ORD-2026-001")).to be < response.body.index("ORD-2026-002")
    expect(response.body).to include("未出荷")
    expect(response.body).to include("出荷済")
  end

  it "index flags overdue orders with server-computed days overdue" do
    travel_to Time.zone.local(2026, 12, 5, 12, 0, 0) do
      get orders_path
      # 2026-12-05 時点で遅延は ORD-2026-001（2026-12-01・未出荷）の4日だけ。
      # 出荷済の ORD-2026-002 は予定日（12-03）を過ぎていても遅延にしない
      expect(response.body.scan('"overdue":true').size).to eq(1)
      expect(response.body).to include('"overdue":true,"days_overdue":4')
      expect(response.body).to include('"overdue":false,"days_overdue":null')
    end
  end

  it "filter by order number, product, recipient, status and date range" do
    get orders_path, params: { order_number: "001" }
    expect(response.body).to include("ORD-2026-001")
    expect(response.body).not_to include("ORD-2026-002")

    get orders_path, params: { product_id: products(:two).id }
    expect(response.body).to include("ORD-2026-002")
    expect(response.body).not_to include("ORD-2026-001")

    get orders_path, params: { recipient_name: "山田" }
    expect(response.body).to include("ORD-2026-001")
    expect(response.body).to include("ORD-2026-003")
    expect(response.body).not_to include("ORD-2026-002")

    get orders_path, params: { status: "shipped" }
    expect(response.body).to include("ORD-2026-002")
    expect(response.body).not_to include("ORD-2026-001")

    get orders_path, params: { delivery_from: "2026-12-02", delivery_to: "2026-12-05" }
    expect(response.body).to include("ORD-2026-002")
    expect(response.body).not_to include("ORD-2026-001")
    expect(response.body).not_to include("ORD-2026-003")
  end

  it "order validations" do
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
    expect(build.call.valid?).to be_truthy
    expect(build.call(order_number: "ORD-2026-001").valid?).to be_falsey
    expect(build.call(status: "unknown").valid?).to be_falsey
    expect(build.call(delivery_date: nil).valid?).to be_falsey
    expect(build.call(with_line: false).valid?).to be_falsey
  end

  it "order line validations" do
    line = OrderLine.new(order: orders(:ord_001), product: products(:two), quantity: 0)
    expect(line.valid?).to be_falsey
    line.quantity = 1
    expect(line.valid?).to be_truthy
    duplicate = OrderLine.new(order: orders(:ord_001), product: products(:one), quantity: 1)
    expect(duplicate.valid?).to be_falsey
  end
end
