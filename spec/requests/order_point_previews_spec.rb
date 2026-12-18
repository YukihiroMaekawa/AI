# frozen_string_literal: true

require "rails_helper"

# 注文画面のポイント表示プレビュー（残高・期限・利用可能上限・
# 付与見込み）。計算はサーバー側（Orders::PointPreview）が正。
RSpec.describe "Order point previews" do
  # 税抜1,000円・税率10%で1個税込1,100円の商品
  let(:item) do
    create_product(code: "PT-PRV-ITEM", name: "プレビュー商品", category: "食品",
                    weight_grams: 100, packing_type: "small", price: 1000, tax_rate: 10)
  end
  let(:unpriced) do
    create_product(code: "PT-PRV-UNPRICED", name: "価格未設定商品", category: "食品",
                    weight_grams: 100, packing_type: "small")
  end
  let(:customer) do
    Customer.create!(code: "CUS-PRV-1", name: "プレビュー顧客", point_balance: 500)
  end

  def grant(points, expires_on:)
    customer.point_lots.create!(
      source_kind: "earned", granted_points: points,
      remaining_points: points, expires_on: expires_on
    )
  end

  def preview(params)
    post order_point_preview_path, params: params, as: :json
    JSON.parse(response.body)
  end

  it "残高・期限間近・最短期限・利用可能上限・付与見込みを返す" do
    grant(200, expires_on: Date.current + 10)
    grant(300, expires_on: Date.current + 100)

    body = preview(customer_id: customer.id, used_points: 100,
                   lines: [ { product_variant_id: item.id, quantity: 1 } ])

    expect(response).to have_http_status(:success)
    expect(body["point_balance"]).to eq(500)
    expect(body["available_points"]).to eq(500)
    expect(body["current_used_points"]).to eq(0)
    expect(body["expiring_soon_points"]).to eq(200)
    expect(body["expiring_soon_days"]).to eq(PointLot::EXPIRING_SOON_DAYS)
    expect(body["nearest_point_expires_on"]).to eq((Date.current + 10).iso8601)
    expect(body["total_before_points"]).to eq(1100)
    # 上限は残高500と注文金額1,100の小さい方
    expect(body["usable_limit"]).to eq(500)
    # 付与見込みはポイント割引後1,000円 × ランク1の1%
    expect(body["earned_points_estimate"]).to eq(10)
    expect(body["rank_label"]).to eq("ランク1")
    expect(body["point_rate_percent"]).to eq(1)
  end

  it "利用可能上限は注文金額で頭打ちになる" do
    customer.update!(point_balance: 5000)
    body = preview(customer_id: customer.id, used_points: 0,
                   lines: [ { product_variant_id: item.id, quantity: 1 } ])
    expect(body["usable_limit"]).to eq(1100)
    expect(body["earned_points_estimate"]).to eq(11)
  end

  it "明細未入力・価格未設定では金額系は nil で残高は返る" do
    body = preview(customer_id: customer.id, used_points: 0,
                   lines: [ { product_variant_id: "", quantity: 1 } ])
    expect(body["point_balance"]).to eq(500)
    expect(body["total_before_points"]).to be_nil
    expect(body["usable_limit"]).to be_nil
    expect(body["earned_points_estimate"]).to be_nil

    body = preview(customer_id: customer.id, used_points: 0,
                   lines: [ { product_variant_id: unpriced.id, quantity: 1 } ])
    expect(body["usable_limit"]).to be_nil
    expect(body["earned_points_estimate"]).to be_nil
  end

  it "編集中注文では現在の使用分を利用可能ポイントに足し戻す" do
    order = Order.new(payment_method: "credit_card", customer: customer, used_points: 300,
                      order_number: "ORD-PRV-1", recipient_name: "プレビュー太郎",
                      recipient_address: "東京都千代田区1-1-1",
                      delivery_date: Date.current + 7, status: "pending")
    order.build_lines([ { product_variant_id: item.id, quantity: 1 } ])
    order.save!
    expect(customer.reload.point_balance).to eq(200)

    body = preview(customer_id: customer.id, order_id: order.id, used_points: 300,
                   lines: [ { product_variant_id: item.id, quantity: 1 } ])
    expect(body["point_balance"]).to eq(200)
    expect(body["current_used_points"]).to eq(300)
    expect(body["available_points"]).to eq(500)
    expect(body["usable_limit"]).to eq(500)
  end

  it "別顧客の注文IDを渡しても現在の使用分は足し戻さない" do
    other = Customer.create!(code: "CUS-PRV-2", name: "別顧客", point_balance: 100)
    order = Order.new(payment_method: "credit_card", customer: other, used_points: 50,
                      order_number: "ORD-PRV-2", recipient_name: "別太郎",
                      recipient_address: "東京都千代田区1-1-1",
                      delivery_date: Date.current + 7, status: "pending")
    order.build_lines([ { product_variant_id: item.id, quantity: 1 } ])
    order.save!

    body = preview(customer_id: customer.id, order_id: order.id, used_points: 0,
                   lines: [ { product_variant_id: item.id, quantity: 1 } ])
    expect(body["current_used_points"]).to eq(0)
    expect(body["available_points"]).to eq(500)
  end

  it "明細が空・個数不正・存在しない商品では金額系は nil" do
    [
      [],
      [ { product_variant_id: item.id, quantity: 0 } ],
      [ { product_variant_id: 999_999, quantity: 1 } ]
    ].each do |lines|
      body = preview(customer_id: customer.id, used_points: 0, lines: lines)
      expect(body["point_balance"]).to eq(500)
      expect(body["usable_limit"]).to be_nil
      expect(body["earned_points_estimate"]).to be_nil
    end
  end

  it "クーポン割引後の金額で上限と付与見込みを計算する" do
    coupon_product = create_product(code: "PT-PRV-COUPON", name: "クーポン商品",
                                     category: "クーポン", weight_grams: 1,
                                     packing_type: "small", price: 0, tax_rate: 10,
                                     coupon: true)
    coupon = Coupon.create!(code: "PT-PRV-CPN", name: "プレビュークーポン",
                            discount_type: "fixed", discount_value: 500,
                            starts_on: Date.current - 1, all_customers: true)
    ProductVariantCoupon.create!(product_variant: coupon_product, coupon: coupon)
    customer.update!(point_balance: 5000)

    body = preview(customer_id: customer.id, used_points: 100,
                   lines: [ { product_variant_id: item.id, quantity: 1 },
                            { product_variant_id: coupon_product.id, quantity: 1 } ])
    # 税込1,100円 - クーポン500円 = 600円が上限、付与は500円×1%
    expect(body["total_before_points"]).to eq(600)
    expect(body["usable_limit"]).to eq(600)
    expect(body["earned_points_estimate"]).to eq(5)
  end

  it "存在しない顧客は404" do
    post order_point_preview_path, params: { customer_id: 999_999, lines: [] }, as: :json
    expect(response).to have_http_status(:not_found)
  end

  it "注文編集画面の初期表示にもプレビューが含まれる" do
    order = Order.new(payment_method: "credit_card", customer: customer, used_points: 100,
                      order_number: "ORD-PRV-3", recipient_name: "プレビュー太郎",
                      recipient_address: "東京都千代田区1-1-1",
                      delivery_date: Date.current + 7, status: "pending")
    order.build_lines([ { product_variant_id: item.id, quantity: 1 } ])
    order.save!

    get edit_order_path(order)
    expect(response).to have_http_status(:success)
    expect(response.body).to include("point_preview")
    expect(response.body).to include("usable_limit")
  end
end
