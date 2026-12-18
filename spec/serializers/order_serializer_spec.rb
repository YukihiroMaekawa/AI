# frozen_string_literal: true

require "rails_helper"

# 画面用注文シリアライザ（OrderSerializer）の表示整形ルール。
# 商品サマリーラベル（先頭明細＋他N件）と、未設定項目の nil 扱いを担保する。
RSpec.describe OrderSerializer do
  it "product label is blank and delivery date is nil for an order without lines" do
    order = Order.new(payment_method: "credit_card", order_number: "ORD-SER-900", recipient_name: "テスト",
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
    order.order_lines.create!(product_variant: product_variants(:two), quantity: 2)

    expect(OrderSerializer.new(order.reload).base[:product_label]).to eq("#{products(:one).label} 他1件")
  end

  # 操作可否フラグ（フロントのボタン出し分け用）はステータスから導出する
  it "exposes action flags derived from the status" do
    flags = ->(status) {
      base = OrderSerializer.new(Order.new(payment_method: "credit_card", status: status)).base
      base.slice(:awaiting_allocation, :packable, :boxed)
    }

    expect(flags.call("pending")).to eq(awaiting_allocation: true, packable: false, boxed: false)
    expect(flags.call("allocated")).to eq(awaiting_allocation: false, packable: true, boxed: false)
    %w[packed shipped partially_returned fully_returned].each do |status|
      expect(flags.call(status)).to eq(awaiting_allocation: false, packable: false, boxed: true)
    end
    expect(flags.call("cancelled")).to eq(awaiting_allocation: false, packable: false, boxed: false)
  end
end
