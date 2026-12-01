# frozen_string_literal: true

require "rails_helper"

# 画面用注文シリアライザ（OrderSerializer）の表示整形ルール。
# 商品サマリーラベル（先頭明細＋他N件）と、未設定項目の nil 扱いを担保する。
RSpec.describe OrderSerializer do
  it "product label is blank and delivery date is nil for an order without lines" do
    order = Order.new(order_number: "ORD-SER-900", recipient_name: "テスト",
                      recipient_address: "東京都", status: "pending")

    base = OrderSerializer.new(order).base
    expect(base[:product_label]).to eq("")
    expect(base[:delivery_date]).to be_nil
    expect(base[:quantity]).to eq(0)
  end

  it "product label is the first line label for a single-line order" do
    order = create_order_with_line(
      order_number: "ORD-SER-901", product: products(:one), quantity: 3,
      recipient_name: "テスト", recipient_address: "東京都",
      delivery_date: Date.new(2026, 12, 20), status: "pending"
    )

    base = OrderSerializer.new(order).base
    expect(base[:product_label]).to eq(products(:one).label)
    expect(base[:delivery_date]).to eq("2026-12-20")
  end

  it "product label appends the count of the remaining lines" do
    order = create_order_with_line(
      order_number: "ORD-SER-902", product: products(:one), quantity: 1,
      recipient_name: "テスト", recipient_address: "東京都",
      delivery_date: Date.new(2026, 12, 20), status: "pending"
    )
    order.order_lines.create!(product: products(:two), quantity: 2)

    expect(OrderSerializer.new(order.reload).base[:product_label]).to eq("#{products(:one).label} 他1件")
  end
end
