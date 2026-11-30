# frozen_string_literal: true

require "test_helper"

# 外部連携用の注文API（/api/v1/orders）のリクエストスペック。
# 仕様は docs/specs/warehouse-system/api-orders.md を参照。
class ApiV1OrdersTest < ActionDispatch::IntegrationTest
  API_KEY = "test-api-key"
  NEW_ORDER_NUMBER = "API-2026-001"

  setup do
    @original_keys = ENV["ORDER_API_KEYS"]
    ENV["ORDER_API_KEYS"] = "#{API_KEY}, second-key"
  end

  teardown do
    if @original_keys.nil?
      ENV.delete("ORDER_API_KEYS")
    else
      ENV["ORDER_API_KEYS"] = @original_keys
    end
  end

  def auth_headers(key = API_KEY)
    { "Authorization" => "Bearer #{key}" }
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

  def response_json
    JSON.parse(response.body)
  end

  # ---- 認証 ----

  test "request without api key is unauthorized" do
    get api_v1_order_path("ORD-2026-001"), as: :json
    assert_response :unauthorized
    assert response_json["errors"].present?
  end

  test "request with wrong api key is unauthorized" do
    get api_v1_order_path("ORD-2026-001"), headers: auth_headers("wrong-key"), as: :json
    assert_response :unauthorized
    assert response_json["errors"].present?
  end

  test "request is unauthorized when no keys are configured (fail-closed)" do
    ENV.delete("ORDER_API_KEYS")
    get api_v1_order_path("ORD-2026-001"), headers: auth_headers, as: :json
    assert_response :unauthorized
    assert response_json["errors"].present?
  end

  test "request with second configured key succeeds" do
    get api_v1_order_path("ORD-2026-001"), headers: auth_headers("second-key"), as: :json
    assert_response :success
    assert_equal "ORD-2026-001", response_json["order_number"]
  end

  # ---- 登録 ----

  test "create order returns 201 with resolved lines and default carrier" do
    assert_difference [ "Order.count", "OrderLine.count" ], 1 do
      post api_v1_orders_path, params: valid_payload, headers: auth_headers, as: :json
    end
    assert_response :created

    body = response_json
    assert_equal NEW_ORDER_NUMBER, body["order_number"]
    assert_equal "pending", body["status"]
    assert_equal "yamato", body["carrier"]
    assert_equal "2026-12-25", body["delivery_date"]
    assert_not body.key?("slip_number")
    assert_equal [ { "product_code" => "SKU-001", "product_name" => "商品A", "quantity" => 2 } ],
                 body["lines"]

    order = Order.find_by!(order_number: NEW_ORDER_NUMBER)
    assert_equal products(:one), order.order_lines.first.product
    assert_equal "yamato", order.carrier
  end

  test "create order with explicit carrier keeps it" do
    post api_v1_orders_path, params: valid_payload(carrier: "sagawa"),
         headers: auth_headers, as: :json
    assert_response :created
    assert_equal "sagawa", response_json["carrier"]
  end

  test "create order merges duplicate product codes into one line" do
    payload = valid_payload(lines: [
                              { product_code: "SKU-001", quantity: 2 },
                              { product_code: "SKU-001", quantity: 3 }
                            ])
    post api_v1_orders_path, params: payload, headers: auth_headers, as: :json
    assert_response :created
    assert_equal [ { "product_code" => "SKU-001", "product_name" => "商品A", "quantity" => 5 } ],
                 response_json["lines"]
  end

  test "create with duplicate order number is unprocessable" do
    assert_no_difference "Order.count" do
      post api_v1_orders_path, params: valid_payload(order_number: "ORD-2026-001"),
           headers: auth_headers, as: :json
    end
    assert_response :unprocessable_entity
    assert response_json["errors"].any? { |e| e.include?("order_number") }
  end

  test "create with unknown product code is unprocessable and identifies the line" do
    payload = valid_payload(lines: [
                              { product_code: "SKU-001", quantity: 1 },
                              { product_code: "NO-SUCH-CODE", quantity: 1 }
                            ])
    assert_no_difference "Order.count" do
      post api_v1_orders_path, params: payload, headers: auth_headers, as: :json
    end
    assert_response :unprocessable_entity
    assert response_json["errors"].any? { |e| e.include?("lines[1].product_code") && e.include?("NO-SUCH-CODE") }
  end

  test "create without required fields is unprocessable" do
    payload = valid_payload
    payload.delete(:recipient_name)
    assert_no_difference "Order.count" do
      post api_v1_orders_path, params: payload, headers: auth_headers, as: :json
    end
    assert_response :unprocessable_entity
    assert response_json["errors"].any? { |e| e.include?("recipient_name") }
  end

  test "create without lines is unprocessable" do
    payload = valid_payload
    payload.delete(:lines)
    assert_no_difference "Order.count" do
      post api_v1_orders_path, params: payload, headers: auth_headers, as: :json
    end
    assert_response :unprocessable_entity
  end

  test "create with invalid quantity is unprocessable" do
    payload = valid_payload(lines: [ { product_code: "SKU-001", quantity: 0 } ])
    assert_no_difference "Order.count" do
      post api_v1_orders_path, params: payload, headers: auth_headers, as: :json
    end
    assert_response :unprocessable_entity
    assert response_json["errors"].any? { |e| e.include?("lines[0].quantity") }
  end

  # ---- 参照 ----

  test "show returns the order with lines" do
    get api_v1_order_path("ORD-2026-001"), headers: auth_headers, as: :json
    assert_response :success

    body = response_json
    assert_equal "ORD-2026-001", body["order_number"]
    assert_equal "pending", body["status"]
    assert_equal "山田太郎", body["recipient_name"]
    assert_equal [ { "product_code" => "SKU-001", "product_name" => "商品A", "quantity" => 3 } ],
                 body["lines"]
  end

  test "show with unknown order number is not found" do
    get api_v1_order_path("ORD-9999-999"), headers: auth_headers, as: :json
    assert_response :not_found
    assert response_json["errors"].present?
  end

  # ---- 更新 ----

  test "update pending order replaces header fields and lines" do
    order = orders(:ord_001)
    patch api_v1_order_path(order.order_number),
          params: {
            recipient_name: "変更花子",
            lines: [ { product_code: "SKU-002", quantity: 7 } ]
          },
          headers: auth_headers, as: :json
    assert_response :success

    body = response_json
    assert_equal "変更花子", body["recipient_name"]
    assert_equal [ { "product_code" => "SKU-002", "product_name" => "商品B", "quantity" => 7 } ],
                 body["lines"]

    order.reload
    assert_equal "変更花子", order.recipient_name
    assert_equal [ products(:two) ], order.order_lines.map(&:product)
  end

  test "update without lines keeps existing lines" do
    order = orders(:ord_001)
    patch api_v1_order_path(order.order_number),
          params: { recipient_phone: "090-9999-9999" },
          headers: auth_headers, as: :json
    assert_response :success
    assert_equal "090-9999-9999", order.reload.recipient_phone
    assert_equal 1, order.order_lines.count
  end

  test "update with an unknown product code in lines is unprocessable and keeps lines" do
    order = orders(:ord_001)
    patch api_v1_order_path(order.order_number),
          params: { lines: [ { product_code: "NO-SUCH", quantity: 1 } ] },
          headers: auth_headers, as: :json
    assert_response :unprocessable_entity
    assert response_json["errors"].any? { |e| e.include?("NO-SUCH") }
    assert_equal [ products(:one) ], order.reload.order_lines.map(&:product)
  end

  test "update with a blank recipient name is unprocessable" do
    order = orders(:ord_001)
    patch api_v1_order_path(order.order_number),
          params: { recipient_name: "" },
          headers: auth_headers, as: :json
    assert_response :unprocessable_entity
    assert response_json["errors"].present?
    assert_equal "山田太郎", order.reload.recipient_name
  end

  test "update with a blank carrier resets it to the default carrier" do
    order = orders(:ord_001)
    order.update!(carrier: "sagawa")

    patch api_v1_order_path(order.order_number),
          params: { carrier: "" },
          headers: auth_headers, as: :json
    assert_response :success
    assert_equal "yamato", response_json["carrier"]
    assert_equal "yamato", order.reload.carrier
  end

  test "update shipped order is conflict" do
    order = create_order_with_line(order_number: "API-2026-102",
                                   product: products(:one), quantity: 1)
    order.update!(status: "shipped")

    patch api_v1_order_path(order.order_number),
          params: { recipient_name: "変更不可" },
          headers: auth_headers, as: :json
    assert_response :conflict
    assert response_json["errors"].any? { |e| e.include?("出荷済みの注文は変更できません") }
    assert_not_equal "変更不可", order.reload.recipient_name
  end

  test "update allocated order is conflict" do
    order = create_order_with_line(order_number: "API-2026-100",
                                   product: products(:one), quantity: 1)
    order.update!(status: "allocated")

    patch api_v1_order_path(order.order_number),
          params: { recipient_name: "変更不可" },
          headers: auth_headers, as: :json
    assert_response :conflict
    assert response_json["errors"].any? { |e| e.include?("引当済み") }
    assert_not_equal "変更不可", order.reload.recipient_name
  end

  test "update cancelled order is conflict" do
    patch api_v1_order_path(orders(:ord_003).order_number),
          params: { recipient_name: "変更不可" },
          headers: auth_headers, as: :json
    assert_response :conflict
    assert response_json["errors"].any? { |e| e.include?("キャンセル済みの注文は変更できません") }
    assert_equal "山田次郎", orders(:ord_003).reload.recipient_name
  end

  test "update unknown order is not found" do
    patch api_v1_order_path("ORD-9999-999"),
          params: { recipient_name: "誰か" },
          headers: auth_headers, as: :json
    assert_response :not_found
    assert response_json["errors"].present?
  end

  # ---- 削除（論理削除） ----

  test "delete pending order cancels it and returns the cancelled order" do
    order = orders(:ord_001)
    delete api_v1_order_path(order.order_number), headers: auth_headers, as: :json
    assert_response :success
    assert_equal "cancelled", response_json["status"]
    assert order.reload.cancelled?
  end

  test "delete allocated order is conflict" do
    order = create_order_with_line(order_number: "API-2026-101",
                                   product: products(:one), quantity: 1)
    order.update!(status: "allocated")

    delete api_v1_order_path(order.order_number), headers: auth_headers, as: :json
    assert_response :conflict
    assert order.reload.allocated?
  end

  test "delete already cancelled order is conflict" do
    order = orders(:ord_003)
    assert order.cancelled?
    delete api_v1_order_path(order.order_number), headers: auth_headers, as: :json
    assert_response :conflict
    assert response_json["errors"].any? { |e| e.include?("キャンセル済み") }
  end

  test "delete unknown order is not found" do
    delete api_v1_order_path("ORD-9999-999"), headers: auth_headers, as: :json
    assert_response :not_found
    assert response_json["errors"].present?
  end
end
