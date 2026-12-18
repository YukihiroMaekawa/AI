# frozen_string_literal: true

require "rails_helper"

# 外部連携用の注文API（/api/v1/orders）の参照・更新・削除のリクエストスペック。
# 仕様は docs/specs/warehouse-system/api-orders.md を参照。
# 認証・登録・金額は api_v1_orders_create_spec.rb。
RSpec.describe "Api::V1 orders" do
  include ApiKeyAuth
  include ApiV1OrderHelpers

  # ---- 参照 ----

  it "show returns the order with lines" do
    get api_v1_order_path("ORD-2026-001"), headers: auth_headers, as: :json
    expect(response).to have_http_status(:success)

    body = response_json
    expect(body["order_number"]).to eq("ORD-2026-001")
    expect(body["status"]).to eq("pending")
    expect(body["recipient_name"]).to eq("山田太郎")
    expect(body["lines"]).to eq([ { "sales_code" => "SKU-001", "product_name" => "商品A", "quantity" => 3, "unit_price" => nil, "tax_rate" => nil, "amount" => nil,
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
    product_variants(:two).update!(price: 1000, tax_rate: 10)
    order = orders(:ord_001)
    patch api_v1_order_path(order.order_number),
          params: {
            recipient_name: "変更花子",
            lines: [ { sales_code: "SKU-002", quantity: 7 } ]
          },
          headers: auth_headers, as: :json
    expect(response).to have_http_status(:success)

    body = response_json
    expect(body["recipient_name"]).to eq("変更花子")
    expect(body["lines"]).to eq([ { "sales_code" => "SKU-002", "product_name" => "商品B", "quantity" => 7, "unit_price" => 1000, "tax_rate" => 10, "amount" => 7000,
              "coupon_code" => nil, "coupon_discount_amount" => 0 } ])
    # 税込7,700円 - 使用ポイント10pt
    expect(body["point_discount_amount"]).to eq(10)
    expect(body["total_amount"]).to eq(7690)

    order.reload
    expect(order.recipient_name).to eq("変更花子")
    expect(order.order_lines.map(&:product_variant)).to eq([ product_variants(:two) ])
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
          params: { lines: [ { sales_code: "NO-SUCH", quantity: 1 } ] },
          headers: auth_headers, as: :json
    expect(response).to have_http_status(:unprocessable_entity)
    expect(response_json["errors"]).to eq([ "lines[0].sales_code: 販売用商品CD「NO-SUCH」が存在しません" ])
    expect(order.reload.order_lines.map(&:product_variant)).to eq([ product_variants(:one) ])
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

  it "update payment method, and a blank value unsets it" do
    order = orders(:ord_001)

    patch api_v1_order_path(order.order_number),
          params: { payment_method: "convenience_store" },
          headers: auth_headers, as: :json
    expect(response).to have_http_status(:success)
    expect(response_json["payment_method"]).to eq("convenience_store")
    expect(order.reload.payment_method).to eq("convenience_store")

    patch api_v1_order_path(order.order_number),
          params: { payment_method: "" },
          headers: auth_headers, as: :json
    expect(response).to have_http_status(:success)
    expect(response_json["payment_method"]).to be_nil
    expect(order.reload.payment_method).to be_nil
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
end
