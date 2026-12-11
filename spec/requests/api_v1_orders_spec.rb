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
    expect(response_json["errors"]).to be_present
  end

  it "request with wrong api key is unauthorized" do
    get api_v1_order_path("ORD-2026-001"), headers: auth_headers("wrong-key"), as: :json
    expect(response).to have_http_status(:unauthorized)
    expect(response_json["errors"]).to be_present
  end

  it "request is unauthorized when no keys are configured (fail-closed)" do
    ENV.delete("ORDER_API_KEYS")
    get api_v1_order_path("ORD-2026-001"), headers: auth_headers, as: :json
    expect(response).to have_http_status(:unauthorized)
    expect(response_json["errors"]).to be_present
  end

  it "request with second configured key succeeds" do
    get api_v1_order_path("ORD-2026-001"), headers: auth_headers("second-key"), as: :json
    expect(response).to have_http_status(:success)
    expect(response_json["order_number"]).to eq("ORD-2026-001")
  end

  # ---- 登録 ----

  it "create order returns 201 with resolved lines and default carrier" do
    expect {
      expect {
        post api_v1_orders_path, params: valid_payload, headers: auth_headers, as: :json
      }.to change { OrderLine.count }.by(1)
    }.to change { Order.count }.by(1)
    expect(response).to have_http_status(:created)

    body = response_json
    expect(body["order_number"]).to eq(NEW_ORDER_NUMBER)
    expect(body["status"]).to eq("pending")
    expect(body["carrier"]).to eq("yamato")
    expect(body["delivery_date"]).to eq("2026-12-25")
    expect(body.key?("slip_number")).to be_falsey
    expect(body["lines"]).to eq([ { "product_code" => "SKU-001", "product_name" => "商品A", "quantity" => 2 } ])

    order = Order.find_by!(order_number: NEW_ORDER_NUMBER)
    expect(order.order_lines.first.product).to eq(products(:one))
    expect(order.carrier).to eq("yamato")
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
    expect(response_json["lines"]).to eq([ { "product_code" => "SKU-001", "product_name" => "商品A", "quantity" => 5 } ])
  end

  it "create with duplicate order number is unprocessable" do
    expect {
      post api_v1_orders_path, params: valid_payload(order_number: "ORD-2026-001"),
           headers: auth_headers, as: :json
    }.not_to change { Order.count }
    expect(response).to have_http_status(:unprocessable_entity)
    expect(response_json["errors"].any? { |e| e.include?("order_number") }).to be_truthy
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
    expect(response_json["errors"].any? { |e| e.include?("lines[1].product_code") && e.include?("NO-SUCH-CODE") }).to be_truthy
  end

  it "create without required fields is unprocessable" do
    payload = valid_payload
    payload.delete(:recipient_name)
    expect {
      post api_v1_orders_path, params: payload, headers: auth_headers, as: :json
    }.not_to change { Order.count }
    expect(response).to have_http_status(:unprocessable_entity)
    expect(response_json["errors"].any? { |e| e.include?("recipient_name") }).to be_truthy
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
    expect(response_json["errors"].any? { |e| e.include?("lines[0].quantity") }).to be_truthy
  end

  # ---- 参照 ----

  it "show returns the order with lines" do
    get api_v1_order_path("ORD-2026-001"), headers: auth_headers, as: :json
    expect(response).to have_http_status(:success)

    body = response_json
    expect(body["order_number"]).to eq("ORD-2026-001")
    expect(body["status"]).to eq("pending")
    expect(body["recipient_name"]).to eq("山田太郎")
    expect(body["lines"]).to eq([ { "product_code" => "SKU-001", "product_name" => "商品A", "quantity" => 3 } ])
  end

  it "show with unknown order number is not found" do
    get api_v1_order_path("ORD-9999-999"), headers: auth_headers, as: :json
    expect(response).to have_http_status(:not_found)
    expect(response_json["errors"]).to be_present
  end

  # ---- 更新 ----

  it "update pending order replaces header fields and lines" do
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
    expect(body["lines"]).to eq([ { "product_code" => "SKU-002", "product_name" => "商品B", "quantity" => 7 } ])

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
    expect(response_json["errors"].any? { |e| e.include?("NO-SUCH") }).to be_truthy
    expect(order.reload.order_lines.map(&:product)).to eq([ products(:one) ])
  end

  it "update with a blank recipient name is unprocessable" do
    order = orders(:ord_001)
    patch api_v1_order_path(order.order_number),
          params: { recipient_name: "" },
          headers: auth_headers, as: :json
    expect(response).to have_http_status(:unprocessable_entity)
    expect(response_json["errors"]).to be_present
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
    expect(response_json["errors"].any? { |e| e.include?("出荷済みの注文は変更できません") }).to be_truthy
    expect(order.reload.recipient_name).not_to eq("変更不可")
  end

  it "returned order status is exposed and update/delete are conflict" do
    order = create_order_with_line(order_number: "API-2026-103",
                                   product: products(:one), quantity: 1)
    order.update!(status: "fully_returned")

    get api_v1_order_path(order.order_number), headers: auth_headers, as: :json
    expect(response).to have_http_status(:success)
    expect(response_json["status"]).to eq("fully_returned")

    patch api_v1_order_path(order.order_number),
          params: { recipient_name: "変更不可" },
          headers: auth_headers, as: :json
    expect(response).to have_http_status(:conflict)
    expect(response_json["errors"].any? { |e| e.include?("返品済みの注文は変更できません") }).to be_truthy

    delete api_v1_order_path(order.order_number), headers: auth_headers, as: :json
    expect(response).to have_http_status(:conflict)
    expect(response_json["errors"].any? { |e| e.include?("返品済みの注文はキャンセルできません") }).to be_truthy
    expect(order.reload.status).to eq("fully_returned")
  end

  it "update allocated order is conflict" do
    order = create_order_with_line(order_number: "API-2026-100",
                                   product: products(:one), quantity: 1)
    order.update!(status: "allocated")

    patch api_v1_order_path(order.order_number),
          params: { recipient_name: "変更不可" },
          headers: auth_headers, as: :json
    expect(response).to have_http_status(:conflict)
    expect(response_json["errors"].any? { |e| e.include?("引当済み") }).to be_truthy
    expect(order.reload.recipient_name).not_to eq("変更不可")
  end

  it "update cancelled order is conflict" do
    patch api_v1_order_path(orders(:ord_003).order_number),
          params: { recipient_name: "変更不可" },
          headers: auth_headers, as: :json
    expect(response).to have_http_status(:conflict)
    expect(response_json["errors"].any? { |e| e.include?("キャンセル済みの注文は変更できません") }).to be_truthy
    expect(orders(:ord_003).reload.recipient_name).to eq("山田次郎")
  end

  it "update unknown order is not found" do
    patch api_v1_order_path("ORD-9999-999"),
          params: { recipient_name: "誰か" },
          headers: auth_headers, as: :json
    expect(response).to have_http_status(:not_found)
    expect(response_json["errors"]).to be_present
  end

  # ---- 削除（論理削除） ----

  it "delete pending order cancels it and returns the cancelled order" do
    order = orders(:ord_001)
    delete api_v1_order_path(order.order_number), headers: auth_headers, as: :json
    expect(response).to have_http_status(:success)
    expect(response_json["status"]).to eq("cancelled")
    expect(order.reload.cancelled?).to be_truthy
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
    expect(response_json["errors"].any? { |e| e.include?("キャンセル済み") }).to be_truthy
  end

  it "delete unknown order is not found" do
    delete api_v1_order_path("ORD-9999-999"), headers: auth_headers, as: :json
    expect(response).to have_http_status(:not_found)
    expect(response_json["errors"]).to be_present
  end
end
