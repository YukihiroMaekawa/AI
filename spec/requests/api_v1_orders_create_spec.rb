# frozen_string_literal: true

require "rails_helper"

# 外部連携用の注文API（/api/v1/orders）の認証・登録・金額のリクエストスペック。
# 仕様は docs/specs/warehouse-system/api-orders.md を参照。
# 参照・更新・削除は api_v1_orders_update_spec.rb。
RSpec.describe "Api::V1 orders" do
  include ApiKeyAuth
  include ApiV1OrderHelpers

  # ---- 認証 ----

  it "request without api key is unauthorized" do
    get api_v1_order_path("ORD-2026-001"), as: :json
    expect(response).to have_http_status(:unauthorized)
    expect(response_json["errors"]).to eq([ "認証に失敗しました" ])
  end

  it "request with wrong api key is unauthorized" do
    get api_v1_order_path("ORD-2026-001"), headers: auth_headers("wrong-key"), as: :json
    expect(response).to have_http_status(:unauthorized)
    expect(response_json["errors"]).to eq([ "認証に失敗しました" ])
  end

  it "request is unauthorized when no keys are configured (fail-closed)" do
    ENV.delete("ORDER_API_KEYS")
    get api_v1_order_path("ORD-2026-001"), headers: auth_headers, as: :json
    expect(response).to have_http_status(:unauthorized)
    expect(response_json["errors"]).to eq([ "認証に失敗しました" ])
  end

  it "request with second configured key succeeds" do
    get api_v1_order_path("ORD-2026-001"), headers: auth_headers("second-key"), as: :json
    expect(response).to have_http_status(:success)
    expect(response_json["order_number"]).to eq("ORD-2026-001")
  end

  # ---- 登録 ----

  context "creating an order with a valid payload" do
    it "creates the order and its lines" do
      expect {
        expect {
          post api_v1_orders_path, params: valid_payload, headers: auth_headers, as: :json
        }.to change { OrderLine.count }.by(1)
      }.to change { Order.count }.by(1)
      expect(response).to have_http_status(:created)

      order = Order.find_by!(order_number: ApiV1OrderHelpers::NEW_ORDER_NUMBER)
      expect(order.order_lines.first.product_variant).to eq(product_variants(:one))
      expect(order.carrier).to eq("yamato")
    end

    context "the response body" do
      before do
        post api_v1_orders_path, params: valid_payload, headers: auth_headers, as: :json
      end

      it "returns the order header with the default carrier" do
        body = response_json
        expect(body["order_number"]).to eq(ApiV1OrderHelpers::NEW_ORDER_NUMBER)
        expect(body["status"]).to eq("pending")
        expect(body["carrier"]).to eq("yamato")
        expect(body["delivery_date"]).to eq("2026-12-25")
        expect(body.key?("slip_number")).to be_falsey
      end

      it "returns the customer and zero points" do
        body = response_json
        expect(body["customer_code"]).to eq("CUS-001")
        expect(body["used_points"]).to eq(0)
        expect(body["earned_points"]).to eq(0)
      end

      it "returns the resolved lines" do
        expect(response_json["lines"]).to eq(
          [ { "sales_code" => "SKU-001", "product_name" => "商品A", "quantity" => 2,
              "unit_price" => nil, "tax_rate" => nil, "amount" => nil,
              "coupon_code" => nil, "coupon_discount_amount" => 0 } ]
        )
      end
    end
  end

  it "create order with explicit carrier keeps it" do
    post api_v1_orders_path, params: valid_payload(carrier: "sagawa"),
         headers: auth_headers, as: :json
    expect(response).to have_http_status(:created)
    expect(response_json["carrier"]).to eq("sagawa")
  end

  it "create order with a payment method keeps it" do
    post api_v1_orders_path, params: valid_payload(payment_method: "cash_on_delivery"),
         headers: auth_headers, as: :json
    expect(response).to have_http_status(:created)
    expect(response_json["payment_method"]).to eq("cash_on_delivery")
    expect(Order.find_by!(order_number: ApiV1OrderHelpers::NEW_ORDER_NUMBER).payment_method)
      .to eq("cash_on_delivery")
  end

  it "create order without a payment method is unprocessable" do
    payload = valid_payload
    payload.delete(:payment_method)
    expect {
      post api_v1_orders_path, params: payload, headers: auth_headers, as: :json
    }.not_to change { Order.count }
    expect(response).to have_http_status(:unprocessable_entity)
  end

  it "create order with a blank payment method is unprocessable" do
    expect {
      post api_v1_orders_path, params: valid_payload(payment_method: ""),
           headers: auth_headers, as: :json
    }.not_to change { Order.count }
    expect(response).to have_http_status(:unprocessable_entity)
  end

  it "create order with an invalid payment method is unprocessable" do
    expect {
      post api_v1_orders_path, params: valid_payload(payment_method: "bitcoin"),
           headers: auth_headers, as: :json
    }.not_to change { Order.count }
    expect(response).to have_http_status(:unprocessable_entity)
  end

  it "create order merges duplicate product codes into one line" do
    payload = valid_payload(lines: [
                              { sales_code: "SKU-001", quantity: 2 },
                              { sales_code: "SKU-001", quantity: 3 }
                            ])
    post api_v1_orders_path, params: payload, headers: auth_headers, as: :json
    expect(response).to have_http_status(:created)
    expect(response_json["lines"]).to eq([ { "sales_code" => "SKU-001", "product_name" => "商品A", "quantity" => 5, "unit_price" => nil, "tax_rate" => nil, "amount" => nil,
              "coupon_code" => nil, "coupon_discount_amount" => 0 } ])
  end

  it "create with duplicate order number is unprocessable" do
    expect {
      post api_v1_orders_path, params: valid_payload(order_number: "ORD-2026-001"),
           headers: auth_headers, as: :json
    }.not_to change { Order.count }
    expect(response).to have_http_status(:unprocessable_entity)
    expect(response_json["errors"]).to eq([ "order_number: has already been taken" ])
  end

  it "create with unknown product code is unprocessable and identifies the line" do
    payload = valid_payload(lines: [
                              { sales_code: "SKU-001", quantity: 1 },
                              { sales_code: "NO-SUCH-CODE", quantity: 1 }
                            ])
    expect {
      post api_v1_orders_path, params: payload, headers: auth_headers, as: :json
    }.not_to change { Order.count }
    expect(response).to have_http_status(:unprocessable_entity)
    expect(response_json["errors"]).to eq([ "lines[1].sales_code: 販売用商品CD「NO-SUCH-CODE」が存在しません" ])
  end

  it "create without required fields is unprocessable" do
    payload = valid_payload
    payload.delete(:recipient_name)
    expect {
      post api_v1_orders_path, params: payload, headers: auth_headers, as: :json
    }.not_to change { Order.count }
    expect(response).to have_http_status(:unprocessable_entity)
    expect(response_json["errors"]).to eq([ "recipient_name: can't be blank" ])
  end

  it "create without lines is unprocessable" do
    payload = valid_payload
    payload.delete(:lines)
    expect {
      post api_v1_orders_path, params: payload, headers: auth_headers, as: :json
    }.not_to change { Order.count }
    expect(response).to have_http_status(:unprocessable_entity)
  end

  it "create with invalid quantity is unprocessable" do
    payload = valid_payload(lines: [ { sales_code: "SKU-001", quantity: 0 } ])
    expect {
      post api_v1_orders_path, params: payload, headers: auth_headers, as: :json
    }.not_to change { Order.count }
    expect(response).to have_http_status(:unprocessable_entity)
    expect(response_json["errors"]).to eq([ "lines[0].quantity: は1以上の整数で入力してください" ])
  end

  it "create without customer_code is unprocessable" do
    payload = valid_payload
    payload.delete(:customer_code)
    expect {
      post api_v1_orders_path, params: payload, headers: auth_headers, as: :json
    }.not_to change { Order.count }
    expect(response).to have_http_status(:unprocessable_entity)
    expect(response_json["errors"]).to eq([ "customer_code: 顧客コードを指定してください" ])
  end

  it "create with unknown customer_code is unprocessable" do
    expect {
      post api_v1_orders_path, params: valid_payload(customer_code: "NO-SUCH"),
           headers: auth_headers, as: :json
    }.not_to change { Order.count }
    expect(response).to have_http_status(:unprocessable_entity)
    expect(response_json["errors"])
      .to eq([ "customer_code: 顧客コード「NO-SUCH」が存在しません" ])
  end

  it "create with used_points redeems from the customer balance" do
    # ポイント利用は金額確定注文のみ（valid_payload は2個。税込2,200円）
    product_variants(:one).update!(price: 1000, tax_rate: 10)
    post api_v1_orders_path, params: valid_payload(used_points: 11),
         headers: auth_headers, as: :json
    expect(response).to have_http_status(:created)
    expect(response_json["used_points"]).to eq(11)
    expect(response_json["point_discount_amount"]).to eq(11)
    expect(response_json["total_amount"]).to eq(2189)
    expect(customers(:cus_one).reload.point_balance).to eq(80)
    tx = PointTransaction.find_by!(order_number: ApiV1OrderHelpers::NEW_ORDER_NUMBER)
    expect(tx.kind).to eq("redeemed")
    expect(tx.balance_after).to eq(80)
  end

  it "create with used_points over the balance is unprocessable" do
    product_variants(:one).update!(price: 1000, tax_rate: 10)
    expect {
      post api_v1_orders_path, params: valid_payload(used_points: 92),
           headers: auth_headers, as: :json
    }.not_to change { Order.count }
    expect(response).to have_http_status(:unprocessable_entity)
    expect(response_json["errors"].sole).to include("used_points:")
    expect(customers(:cus_one).reload.point_balance).to eq(91)
  end

  # ---- 金額 ----

  context "creating an order for a priced product" do
    before do
      product_variants(:one).update!(price: 1000, tax_rate: 10)
      post api_v1_orders_path, params: valid_payload, headers: auth_headers, as: :json
    end

    it "returns the subtotal, tax and total amounts" do
      expect(response).to have_http_status(:created)
      expect(response_json["subtotal"]).to eq(2000)
      expect(response_json["tax_total"]).to eq(200)
      expect(response_json["total_amount"]).to eq(2200)
    end

    it "returns the tax breakdown by rate" do
      expect(response_json["tax_breakdown"]).to eq(
        [ { "tax_rate" => 10, "taxable_amount" => 2000, "tax_amount" => 200 } ]
      )
    end

    it "snapshots the unit price and tax rate on the line" do
      line = response_json["lines"].first
      expect(line["unit_price"]).to eq(1000)
      expect(line["tax_rate"]).to eq(10)
      expect(line["amount"]).to eq(2000)
    end
  end

  it "amounts are null when the product price is unset" do
    post api_v1_orders_path, params: valid_payload, headers: auth_headers, as: :json

    expect(response_json["subtotal"]).to be_nil
    expect(response_json["total_amount"]).to be_nil
    expect(response_json["lines"].first["unit_price"]).to be_nil
  end
end
