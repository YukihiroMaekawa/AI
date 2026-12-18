# frozen_string_literal: true

require "rails_helper"

RSpec.describe "Coupons" do
  let(:today) { Time.zone.today }
  let(:coupon_product) do
    create_product(code: "CPN-PRODUCT", name: "クーポン商品", category: "クーポン",
                    weight_grams: 1, packing_type: "small", price: 0, tax_rate: 10,
                    coupon: true)
  end

  def valid_params(overrides = {})
    { coupon: {
      code: "CPN-500", name: "500円引きクーポン", discount_type: "fixed",
      discount_value: 500, starts_on: today.iso8601, ends_on: "",
      all_customers: false, customer_ids: [ customers(:cus_one).id ],
      product_variant_ids: [ coupon_product.id ]
    }.merge(overrides) }
  end

  it "create issues a coupon with target customers and product links" do
    expect {
      post coupons_path, params: valid_params
    }.to change { Coupon.count }.by(1)
      .and change { CouponCustomer.count }.by(1)
      .and change { ProductVariantCoupon.count }.by(1)
    expect(response).to redirect_to(coupons_path)

    coupon = Coupon.find_by!(code: "CPN-500")
    expect(coupon.ends_on).to be_nil
    expect(coupon.customers).to eq([ customers(:cus_one) ])
    expect(coupon.product_variants).to eq([ coupon_product ])
  end

  it "create from flat JSON body like the Inertia form sends" do
    post coupons_path, params: valid_params[:coupon], as: :json

    expect(response).to redirect_to(coupons_path)
    expect(Coupon.find_by(code: "CPN-500")).to be_present
  end

  it "create without target customers and not all-customers is rejected" do
    expect {
      post coupons_path, params: valid_params(customer_ids: [])
    }.not_to change { Coupon.count }
    expect(response).to redirect_to(new_coupon_path)
    follow_redirect!
    expect(response.body).to include("対象顧客を選択するか")
  end

  it "create with overlapping period for the same product is rejected" do
    post coupons_path, params: valid_params
    expect {
      post coupons_path, params: valid_params(code: "CPN-600")
    }.not_to change { Coupon.count }
    expect(response).to redirect_to(new_coupon_path)
    follow_redirect!
    expect(response.body).to include("期間が重なります")
  end

  it "index lists coupons with labels and filters" do
    post coupons_path, params: valid_params
    post coupons_path, params: valid_params(code: "CPN-10P", name: "10%引き",
                                            discount_type: "percentage", discount_value: 10,
                                            all_customers: true, customer_ids: [],
                                            product_variant_ids: [])

    get coupons_path
    expect(response).to have_http_status(:success)
    expect(inertia_component).to eq("coupons/index")
    expect(inertia_prop_values("coupons", "code")).to eq(%w[CPN-10P CPN-500])
    expect(inertia_prop_values("coupons", "discount_label")).to eq([ "10%引き", "500円引き" ])
    expect(inertia_prop_values("coupons", "status_label")).to eq([ "利用可能", "利用可能" ])
    expect(inertia_prop_values("coupons", "target_label").last).to include("CUS-001")

    get coupons_path, params: { code: "10P" }
    expect(inertia_prop_values("coupons", "code")).to eq(%w[CPN-10P])
  end

  it "update changes links but not the code" do
    post coupons_path, params: valid_params
    coupon = Coupon.find_by!(code: "CPN-500")

    patch coupon_path(coupon), params: valid_params(
      code: "CHANGED", name: "変更後", all_customers: true, customer_ids: [], product_variant_ids: []
    )

    expect(response).to redirect_to(coupons_path)
    coupon.reload
    expect(coupon.code).to eq("CPN-500")
    expect(coupon.name).to eq("変更後")
    expect(coupon.all_customers).to be(true)
    expect(coupon.coupon_customers).to be_empty
    expect(coupon.product_variant_coupons).to be_empty
  end

  it "update with invalid values is rejected" do
    post coupons_path, params: valid_params
    coupon = Coupon.find_by!(code: "CPN-500")

    patch coupon_path(coupon), params: valid_params(discount_value: 0)

    expect(response).to redirect_to(edit_coupon_path(coupon))
    expect(coupon.reload.discount_value).to eq(500)
  end

  it "new and edit forms render" do
    get new_coupon_path
    expect(response).to have_http_status(:success)
    expect(inertia_component).to eq("coupons/new")

    post coupons_path, params: valid_params(ends_on: (today + 30).iso8601)
    coupon = Coupon.find_by!(code: "CPN-500")
    get edit_coupon_path(coupon)
    expect(response).to have_http_status(:success)
    expect(inertia_component).to eq("coupons/edit")
    expect(inertia_props.fetch("coupon")["ends_on"]).to eq((today + 30).iso8601)
  end

  it "destroy removes an unused coupon" do
    post coupons_path, params: valid_params
    coupon = Coupon.find_by!(code: "CPN-500")

    expect {
      delete coupon_path(coupon)
    }.to change { Coupon.count }.by(-1)
    expect(response).to redirect_to(coupons_path)
  end

  it "order registration through the screen applies the coupon and tells when used" do
    item = create_product(code: "CPN-ITEM", name: "通常商品", category: "食品",
                           weight_grams: 100, packing_type: "small", price: 1000,
                           tax_rate: 10)
    post coupons_path, params: valid_params
    order_params = lambda do |number|
      { order: {
        order_number: number, customer_id: customers(:cus_one).id, used_points: 0,
        lines: [ { product_variant_id: item.id, quantity: 2 },
                 { product_variant_id: coupon_product.id, quantity: 1 } ],
        recipient_name: "山田太郎", recipient_address: "東京都千代田区1-1-1",
        delivery_date: (today + 7).iso8601, status: "pending", carrier: "yamato",
        payment_method: "credit_card"
      } }
    end

    post orders_path, params: order_params.call("CPN-REQ-1")
    expect(response).to redirect_to(orders_path)
    order = Order.find_by!(order_number: "CPN-REQ-1")
    expect(order.discount_total).to eq(500)
    expect(order.total_amount).to eq(1700)

    expect {
      post orders_path, params: order_params.call("CPN-REQ-2")
    }.not_to change { Order.count }
    expect(response).to redirect_to(new_order_path)
    follow_redirect!
    expect(response.body).to include("利用済みです")
  end
end
