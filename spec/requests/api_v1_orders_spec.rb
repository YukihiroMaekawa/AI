# frozen_string_literal: true

require "rails_helper"

# 外部連携用の注文API（/api/v1/orders）のリクエストスペック。
# 仕様は docs/specs/warehouse-system/api-orders.md を参照。
RSpec.describe "Api::V1 orders" do
  include ApiKeyAuth

  NEW_ORDER_NUMBER = "API-2026-001"

  # 2番目の登録キーでも認証できることを検証するため、許可キーは2つ登録する
  def api_keys
    "#{ApiKeyAuth::API_KEY}, second-key"
  end

  def valid_payload(overrides = {})
    {
      order_number: NEW_ORDER_NUMBER,
      customer_code: "CUS-001",
      used_points: 0,
      recipient_name: "連携太郎",
      recipient_address: "東京都千代田区9-9-9",
      recipient_phone: "03-0000-0000",
      delivery_date: "2026-12-25",
      lines: [ { product_code: "SKU-001", quantity: 2 } ]
    }.merge(overrides)
  end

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

      order = Order.find_by!(order_number: NEW_ORDER_NUMBER)
      expect(order.order_lines.first.product).to eq(products(:one))
      expect(order.carrier).to eq("yamato")
    end

    context "the response body" do
      before do
        post api_v1_orders_path, params: valid_payload, headers: auth_headers, as: :json
      end

      it "returns the order header with the default carrier" do
        body = response_json
        expect(body["order_number"]).to eq(NEW_ORDER_NUMBER)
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
          [ { "product_code" => "SKU-001", "product_name" => "商品A", "quantity" => 2,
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

  it "create order merges duplicate product codes into one line" do
    payload = valid_payload(lines: [
                              { product_code: "SKU-001", quantity: 2 },
                              { product_code: "SKU-001", quantity: 3 }
                            ])
    post api_v1_orders_path, params: payload, headers: auth_headers, as: :json
    expect(response).to have_http_status(:created)
    expect(response_json["lines"]).to eq([ { "product_code" => "SKU-001", "product_name" => "商品A", "quantity" => 5, "unit_price" => nil, "tax_rate" => nil, "amount" => nil,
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
                              { product_code: "SKU-001", quantity: 1 },
                              { product_code: "NO-SUCH-CODE", quantity: 1 }
                            ])
    expect {
      post api_v1_orders_path, params: payload, headers: auth_headers, as: :json
    }.not_to change { Order.count }
    expect(response).to have_http_status(:unprocessable_entity)
    expect(response_json["errors"]).to eq([ "lines[1].product_code: 商品コード「NO-SUCH-CODE」が存在しません" ])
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
    payload = valid_payload(lines: [ { product_code: "SKU-001", quantity: 0 } ])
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
    products(:one).update!(price: 1000, tax_rate: 10)
    post api_v1_orders_path, params: valid_payload(used_points: 11),
         headers: auth_headers, as: :json
    expect(response).to have_http_status(:created)
    expect(response_json["used_points"]).to eq(11)
    expect(response_json["point_discount_amount"]).to eq(11)
    expect(response_json["total_amount"]).to eq(2189)
    expect(customers(:cus_one).reload.point_balance).to eq(80)
    tx = PointTransaction.find_by!(order_number: NEW_ORDER_NUMBER)
    expect(tx.kind).to eq("redeemed")
    expect(tx.balance_after).to eq(80)
  end

  it "create with used_points over the balance is unprocessable" do
    products(:one).update!(price: 1000, tax_rate: 10)
    expect {
      post api_v1_orders_path, params: valid_payload(used_points: 92),
           headers: auth_headers, as: :json
    }.not_to change { Order.count }
    expect(response).to have_http_status(:unprocessable_entity)
    expect(response_json["errors"].sole).to include("used_points:")
    expect(customers(:cus_one).reload.point_balance).to eq(91)
  end

  # ---- 参照 ----

  it "show returns the order with lines" do
    get api_v1_order_path("ORD-2026-001"), headers: auth_headers, as: :json
    expect(response).to have_http_status(:success)

    body = response_json
    expect(body["order_number"]).to eq("ORD-2026-001")
    expect(body["status"]).to eq("pending")
    expect(body["recipient_name"]).to eq("山田太郎")
    expect(body["lines"]).to eq([ { "product_code" => "SKU-001", "product_name" => "商品A", "quantity" => 3, "unit_price" => nil, "tax_rate" => nil, "amount" => nil,
              "coupon_code" => nil, "coupon_discount_amount" => 0 } ])
  end

  it "show with unknown order number is not found" do
    get api_v1_order_path("ORD-9999-999"), headers: auth_headers, as: :json
    expect(response).to have_http_status(:not_found)
    expect(response_json["errors"]).to eq([ "注文番号 ORD-9999-999 の注文が見つかりません" ])
  end

  # ---- 更新 ----

  it "update pending order replaces header fields and lines" do
    # ord_001 は使用ポイント10ptのため、差し替え先も金額確定商品にする
    products(:two).update!(price: 1000, tax_rate: 10)
    order = orders(:ord_001)
    patch api_v1_order_path(order.order_number),
          params: {
            recipient_name: "変更花子",
            lines: [ { product_code: "SKU-002", quantity: 7 } ]
          },
          headers: auth_headers, as: :json
    expect(response).to have_http_status(:success)

    body = response_json
    expect(body["recipient_name"]).to eq("変更花子")
    expect(body["lines"]).to eq([ { "product_code" => "SKU-002", "product_name" => "商品B", "quantity" => 7, "unit_price" => 1000, "tax_rate" => 10, "amount" => 7000,
              "coupon_code" => nil, "coupon_discount_amount" => 0 } ])
    # 税込7,700円 - 使用ポイント10pt
    expect(body["point_discount_amount"]).to eq(10)
    expect(body["total_amount"]).to eq(7690)

    order.reload
    expect(order.recipient_name).to eq("変更花子")
    expect(order.order_lines.map(&:product)).to eq([ products(:two) ])
  end

  it "update without lines keeps existing lines" do
    order = orders(:ord_001)
    patch api_v1_order_path(order.order_number),
          params: { recipient_phone: "090-9999-9999" },
          headers: auth_headers, as: :json
    expect(response).to have_http_status(:success)
    expect(order.reload.recipient_phone).to eq("090-9999-9999")
    expect(order.order_lines.count).to eq(1)
  end

  it "update with an unknown product code in lines is unprocessable and keeps lines" do
    order = orders(:ord_001)
    patch api_v1_order_path(order.order_number),
          params: { lines: [ { product_code: "NO-SUCH", quantity: 1 } ] },
          headers: auth_headers, as: :json
    expect(response).to have_http_status(:unprocessable_entity)
    expect(response_json["errors"]).to eq([ "lines[0].product_code: 商品コード「NO-SUCH」が存在しません" ])
    expect(order.reload.order_lines.map(&:product)).to eq([ products(:one) ])
  end

  it "update with a blank recipient name is unprocessable" do
    order = orders(:ord_001)
    patch api_v1_order_path(order.order_number),
          params: { recipient_name: "" },
          headers: auth_headers, as: :json
    expect(response).to have_http_status(:unprocessable_entity)
    expect(response_json["errors"]).to eq([ "recipient_name: can't be blank" ])
    expect(order.reload.recipient_name).to eq("山田太郎")
  end

  it "update with a blank carrier resets it to the default carrier" do
    order = orders(:ord_001)
    order.update!(carrier: "sagawa")

    patch api_v1_order_path(order.order_number),
          params: { carrier: "" },
          headers: auth_headers, as: :json
    expect(response).to have_http_status(:success)
    expect(response_json["carrier"]).to eq("yamato")
    expect(order.reload.carrier).to eq("yamato")
  end

  it "update shipped order is conflict" do
    order = create_order_with_line(order_number: "API-2026-102",
                                   product: products(:one), quantity: 1)
    order.update!(status: "shipped")

    patch api_v1_order_path(order.order_number),
          params: { recipient_name: "変更不可" },
          headers: auth_headers, as: :json
    expect(response).to have_http_status(:conflict)
    expect(response_json["errors"]).to eq([ "出荷済みの注文は変更できません" ])
    expect(order.reload.recipient_name).not_to eq("変更不可")
  end

  context "a returned order" do
    let(:order) do
      create_order_with_line(order_number: "API-2026-103",
                             product: products(:one), quantity: 1)
        .tap { |created| created.update!(status: "fully_returned") }
    end

    it "exposes the fully_returned status" do
      get api_v1_order_path(order.order_number), headers: auth_headers, as: :json

      expect(response).to have_http_status(:success)
      expect(response_json["status"]).to eq("fully_returned")
    end

    it "rejects update with conflict" do
      patch api_v1_order_path(order.order_number),
            params: { recipient_name: "変更不可" },
            headers: auth_headers, as: :json

      expect(response).to have_http_status(:conflict)
      expect(response_json["errors"]).to eq([ "返品済みの注文は変更できません" ])
      expect(order.reload.recipient_name).not_to eq("変更不可")
    end

    it "rejects delete with conflict and keeps the status" do
      delete api_v1_order_path(order.order_number), headers: auth_headers, as: :json

      expect(response).to have_http_status(:conflict)
      expect(response_json["errors"]).to eq([ "返品済みの注文はキャンセルできません" ])
      expect(order.reload.status).to eq("fully_returned")
    end
  end

  context "a partially_shipped order" do
    let(:order) do
      create_order_with_line(order_number: "API-2026-104",
                             product: products(:one), quantity: 1)
        .tap { |created| created.update!(status: "partially_shipped") }
    end

    it "exposes the partially_shipped status" do
      get api_v1_order_path(order.order_number), headers: auth_headers, as: :json

      expect(response).to have_http_status(:success)
      expect(response_json["status"]).to eq("partially_shipped")
    end

    it "rejects update with conflict" do
      patch api_v1_order_path(order.order_number),
            params: { recipient_name: "変更不可" },
            headers: auth_headers, as: :json

      expect(response).to have_http_status(:conflict)
      expect(response_json["errors"]).to eq([ "一部出荷済みの注文は変更できません" ])
      expect(order.reload.recipient_name).not_to eq("変更不可")
    end

    it "rejects delete with conflict and keeps the status" do
      delete api_v1_order_path(order.order_number), headers: auth_headers, as: :json

      expect(response).to have_http_status(:conflict)
      expect(response_json["errors"]).to eq([ "一部出荷済みの注文はキャンセルできません" ])
      expect(order.reload.status).to eq("partially_shipped")
    end
  end

  it "update allocated order is conflict" do
    order = create_order_with_line(order_number: "API-2026-100",
                                   product: products(:one), quantity: 1)
    order.update!(status: "allocated")

    patch api_v1_order_path(order.order_number),
          params: { recipient_name: "変更不可" },
          headers: auth_headers, as: :json
    expect(response).to have_http_status(:conflict)
    expect(response_json["errors"]).to eq([ "引当済みの注文は変更できません。先に引当を取り消してください" ])
    expect(order.reload.recipient_name).not_to eq("変更不可")
  end

  it "update cancelled order is conflict" do
    patch api_v1_order_path(orders(:ord_003).order_number),
          params: { recipient_name: "変更不可" },
          headers: auth_headers, as: :json
    expect(response).to have_http_status(:conflict)
    expect(response_json["errors"]).to eq([ "キャンセル済みの注文は変更できません" ])
    expect(orders(:ord_003).reload.recipient_name).to eq("山田次郎")
  end

  it "update unknown order is not found" do
    patch api_v1_order_path("ORD-9999-999"),
          params: { recipient_name: "誰か" },
          headers: auth_headers, as: :json
    expect(response).to have_http_status(:not_found)
    expect(response_json["errors"]).to eq([ "注文番号 ORD-9999-999 の注文が見つかりません" ])
  end

  it "update cannot change the customer, but can change used points while pending" do
    order = orders(:ord_001)
    patch api_v1_order_path(order.order_number),
          params: { customer_code: "CUS-002" },
          headers: auth_headers, as: :json
    expect(response).to have_http_status(:unprocessable_entity)
    expect(order.reload.customer).to eq(customers(:cus_one))

    # 未出荷の間は使用ポイントを変更でき、差分が残高へ返る
    patch api_v1_order_path(order.order_number),
          params: { used_points: 1 },
          headers: auth_headers, as: :json
    expect(response).to have_http_status(:success)
    expect(order.reload.used_points).to eq(1)
    expect(customers(:cus_one).reload.point_balance).to eq(100)
  end

  # ---- 削除（論理削除） ----

  it "delete pending order cancels it and returns the cancelled order" do
    order = orders(:ord_001)
    delete api_v1_order_path(order.order_number), headers: auth_headers, as: :json
    expect(response).to have_http_status(:success)
    expect(response_json["status"]).to eq("cancelled")
    expect(order.reload.cancelled?).to be_truthy
    # 利用済み10ptが顧客へ返還される
    expect(customers(:cus_one).reload.point_balance).to eq(101)
  end

  it "delete allocated order is conflict" do
    order = create_order_with_line(order_number: "API-2026-101",
                                   product: products(:one), quantity: 1)
    order.update!(status: "allocated")

    delete api_v1_order_path(order.order_number), headers: auth_headers, as: :json
    expect(response).to have_http_status(:conflict)
    expect(order.reload.allocated?).to be_truthy
  end

  it "delete already cancelled order is conflict" do
    order = orders(:ord_003)
    expect(order.cancelled?).to be_truthy
    delete api_v1_order_path(order.order_number), headers: auth_headers, as: :json
    expect(response).to have_http_status(:conflict)
    expect(response_json["errors"]).to eq([ "注文 ORD-2026-003 は既にキャンセル済みです" ])
  end

  it "delete unknown order is not found" do
    delete api_v1_order_path("ORD-9999-999"), headers: auth_headers, as: :json
    expect(response).to have_http_status(:not_found)
    expect(response_json["errors"]).to eq([ "注文番号 ORD-9999-999 の注文が見つかりません" ])
  end

  context "creating an order for a priced product" do
    before do
      products(:one).update!(price: 1000, tax_rate: 10)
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
