# frozen_string_literal: true

require "test_helper"

# 画面用注文シリアライザ（OrderSerializer）の表示整形ルール。
# 商品サマリーラベル（先頭明細＋他N件）と、未設定項目の nil 扱いを担保する。
class OrderSerializerTest < ActiveSupport::TestCase
  test "product label is blank and delivery date is nil for an order without lines" do
    order = Order.new(order_number: "ORD-SER-900", recipient_name: "テスト",
                      recipient_address: "東京都", status: "pending")

    base = OrderSerializer.new(order).base
    assert_equal "", base[:product_label]
    assert_nil base[:delivery_date]
    assert_equal 0, base[:quantity]
  end

  test "product label is the first line label for a single-line order" do
    order = create_order_with_line(
      order_number: "ORD-SER-901", product: products(:one), quantity: 3,
      recipient_name: "テスト", recipient_address: "東京都",
      delivery_date: Date.new(2026, 12, 20), status: "pending"
    )

    base = OrderSerializer.new(order).base
    assert_equal products(:one).label, base[:product_label]
    assert_equal "2026-12-20", base[:delivery_date]
  end

  test "product label appends the count of the remaining lines" do
    order = create_order_with_line(
      order_number: "ORD-SER-902", product: products(:one), quantity: 1,
      recipient_name: "テスト", recipient_address: "東京都",
      delivery_date: Date.new(2026, 12, 20), status: "pending"
    )
    order.order_lines.create!(product: products(:two), quantity: 2)

    assert_equal "#{products(:one).label} 他1件", OrderSerializer.new(order.reload).base[:product_label]
  end
end
