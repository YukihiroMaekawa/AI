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
    expect(inertia_prop_values("orders", "order_number")).to eq(%w[ORD-2026-001])

    get orders_path, params: { product_variant_id: product_variants(:two).id }
    expect(inertia_prop_values("orders", "order_number")).to eq(%w[ORD-2026-002])

    get orders_path, params: { recipient_name: "山田" }
    expect(inertia_prop_values("orders", "order_number")).to eq(%w[ORD-2026-001 ORD-2026-003])

    get orders_path, params: { status: "shipped" }
    expect(inertia_prop_values("orders", "order_number")).to eq(%w[ORD-2026-002])

    get orders_path, params: { delivery_from: "2026-12-02", delivery_to: "2026-12-05" }
    expect(inertia_prop_values("orders", "order_number")).to eq(%w[ORD-2026-002])
  end

  it "order validations" do
    build = ->(overrides = {}) {
      overrides = overrides.dup
      with_line = overrides.key?(:with_line) ? overrides.delete(:with_line) : true
      order = Order.new({ payment_method: "credit_card",
        customer: customers(:cus_one),
        order_number: "ORD-X-1",
        recipient_name: "誰か", recipient_address: "どこか", delivery_date: Date.new(2026, 12, 1)
      }.merge(overrides))
      order.order_lines.build(product_variant: product_variants(:one), quantity: 1) if with_line
      order
    }
    expect(build.call.valid?).to be_truthy
    expect(build.call(order_number: "ORD-2026-001").valid?).to be_falsey
    expect(build.call(status: "unknown").valid?).to be_falsey
    expect(build.call(delivery_date: nil).valid?).to be_falsey
    expect(build.call(payment_method: nil).valid?).to be_falsey
    expect(build.call(with_line: false).valid?).to be_falsey
  end

  it "order line validations" do
    line = OrderLine.new(order: orders(:ord_001), product_variant: product_variants(:two), quantity: 0)
    expect(line.valid?).to be_falsey
    line.quantity = 1
    expect(line.valid?).to be_truthy
    duplicate = OrderLine.new(order: orders(:ord_001), product_variant: product_variants(:one), quantity: 1)
    expect(duplicate.valid?).to be_falsey
  end

  it "index props include total_amount (tax included), null when price is unset" do
    priced = create_product(code: "SKU-AMT", price: 1000, tax_rate: 10)
    create_order_with_line(order_number: "ORD-AMT-001", product: priced, quantity: 2)

    get orders_path, params: { order_number: "ORD-AMT-001" }
    expect(inertia_prop_values("orders", "total_amount")).to eq([ 2200 ])

    # 既存注文（価格未設定の商品）は金額未確定として null
    get orders_path, params: { order_number: "ORD-2026-001" }
    expect(inertia_prop_values("orders", "total_amount")).to eq([ nil ])
  end

  it "edit props include amounts breakdown" do
    priced = create_product(code: "SKU-AMT2", price: 500, tax_rate: 8)
    order = create_order_with_line(order_number: "ORD-AMT-002", product: priced, quantity: 2)

    get edit_order_path(order)

    amounts = inertia_props["amounts"]
    expect(amounts["subtotal"]).to eq(1000)
    expect(amounts["tax_total"]).to eq(80)
    expect(amounts["total_amount"]).to eq(1080)
    expect(amounts["lines"].first["unit_price"]).to eq(500)
    expect(amounts["lines"].first["amount"]).to eq(1000)
  end

  it "shows a server-calculated arrival window in the list and order detail" do
    order = orders(:ord_002)
    order.update!(
      arrival_window_start_at: Time.zone.local(2026, 12, 3, 10),
      arrival_window_end_at: Time.zone.local(2026, 12, 3, 12)
    )

    get orders_path, params: { order_number: order.order_number }
    expect(inertia_prop_values("orders", "arrival_window_label")).to eq([ "10:00〜12:00" ])

    get edit_order_path(order)
    expect(inertia_props.fetch("arrival_window_label")).to eq("10:00〜12:00")
  end
end
