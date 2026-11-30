# frozen_string_literal: true

require "test_helper"

# 外部連携用の在庫引当API（/api/v1/orders/:order_number/allocations）のリクエストスペック。
# 仕様は docs/specs/warehouse-system/api-orders.md を参照。
class ApiV1AllocationsTest < ActionDispatch::IntegrationTest
  API_KEY = "test-api-key"

  setup do
    @original_keys = ENV["ORDER_API_KEYS"]
    ENV["ORDER_API_KEYS"] = API_KEY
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

  def response_json
    JSON.parse(response.body)
  end

  def allocate_via_api(order_number, warehouse_code: "MAIN")
    post api_v1_order_allocations_path(order_number),
         params: { warehouse_code: warehouse_code }, headers: auth_headers, as: :json
  end

  # ---- 認証 ----

  test "allocate without api key is unauthorized" do
    post api_v1_order_allocations_path(orders(:ord_001).order_number),
         params: { warehouse_code: "MAIN" }, as: :json
    assert_response :unauthorized
    assert orders(:ord_001).reload.pending?
  end

  test "release without api key is unauthorized" do
    # 取消可能な状態（引当済み）まで進めてから、キーなしで取消を試みる。
    # 未引当の注文だと「認証で弾かれた」のか「状態ガードで弾かれた」のか
    # 区別がつかないため、状態が変わっていないことまで確認する。
    order = orders(:ord_001)
    allocate_via_api(order.order_number)
    assert_response :created

    delete api_v1_order_allocations_path(order.order_number), as: :json
    assert_response :unauthorized
    assert order.reload.allocated?
    assert_equal 1, order.allocations.count
    assert_equal 3, stocks(:a_001).reload.allocated_quantity
  end

  # ---- 引当 ----

  test "allocate returns 201 with split result and no slip number" do
    order = orders(:ord_001) # SKU-001 ×3、メイン倉庫に 10 + 20 個
    stock = stocks(:a_001)

    allocate_via_api(order.order_number)
    assert_response :created

    body = response_json
    assert_equal order.order_number, body["order_number"]
    assert_equal "allocated", body["status"]
    assert_equal "MAIN", body["warehouse_code"]
    assert_not body.key?("slip_number")
    assert_equal [ { "product_code" => "SKU-001", "quantity" => 3,
                     "location_code" => "A001", "shelf_code" => "001" } ],
                 body["allocations"]

    assert order.reload.allocated?
    assert_equal warehouses(:main), order.warehouse
    assert_equal 3, stock.reload.allocated_quantity
  end

  test "allocate splits across shelves in location and shelf code order" do
    order = create_order_with_line(order_number: "API-2026-200",
                                   product: products(:one), quantity: 15)

    allocate_via_api(order.order_number)
    assert_response :created
    assert_equal [
      { "product_code" => "SKU-001", "quantity" => 10,
        "location_code" => "A001", "shelf_code" => "001" },
      { "product_code" => "SKU-001", "quantity" => 5,
        "location_code" => "A001", "shelf_code" => "002" }
    ], response_json["allocations"]
  end

  test "allocate without warehouse code is unprocessable" do
    order = orders(:ord_001)
    post api_v1_order_allocations_path(order.order_number),
         params: {}, headers: auth_headers, as: :json
    assert_response :unprocessable_entity
    assert response_json["errors"].any? { |e| e.include?("warehouse_code") }
    assert order.reload.pending?
  end

  test "allocate with unknown warehouse code is unprocessable" do
    allocate_via_api(orders(:ord_001).order_number, warehouse_code: "NO-SUCH")
    assert_response :unprocessable_entity
    assert response_json["errors"].any? { |e| e.include?("warehouse_code") && e.include?("NO-SUCH") }
    assert orders(:ord_001).reload.pending?
  end

  test "allocate with insufficient stock is unprocessable and leaves no partial allocation" do
    order = create_order_with_line(order_number: "API-2026-201",
                                   product: products(:one), quantity: 31) # メイン倉庫は合計30個

    assert_no_difference "Allocation.count" do
      allocate_via_api(order.order_number)
    end
    assert_response :unprocessable_entity

    errors = response_json["errors"]
    assert errors.any? { |e| e.include?("SKU-001") && e.include?("31") && e.include?("30") },
           "不足明細（商品コード・必要数・引当可能数）が返ること: #{errors}"
    assert order.reload.pending?
    assert_equal 0, stocks(:a_001).reload.allocated_quantity
    assert_equal 0, stocks(:a_002).reload.allocated_quantity
  end

  test "allocate an already allocated order is conflict" do
    order = orders(:ord_001)
    allocate_via_api(order.order_number)
    assert_response :created

    allocate_via_api(order.order_number)
    assert_response :conflict
    assert response_json["errors"].any? { |e| e.include?("引当済み") }
  end

  test "allocate a packed order is conflict" do
    order = create_order_with_line(order_number: "API-2026-203",
                                   product: products(:one), quantity: 2)
    OrderAllocator.new(order, warehouse: warehouses(:main)).allocate!
    BoxPacker.new(order.reload).pack!
    assert order.reload.packed?

    allocate_via_api(order.order_number)
    assert_response :conflict
    assert response_json["errors"].any? { |e| e.include?("箱割り済みの注文は引当できません") }
    assert order.reload.packed?
  end

  test "allocate a shipped order is conflict" do
    allocate_via_api(orders(:ord_002).order_number)
    assert_response :conflict
    assert response_json["errors"].any? { |e| e.include?("出荷済みの注文は引当できません") }
  end

  test "allocate a cancelled order is conflict" do
    allocate_via_api(orders(:ord_003).order_number)
    assert_response :conflict
    assert response_json["errors"].any? { |e| e.include?("キャンセル済みの注文は引当できません") }
  end

  test "allocate unknown order is not found" do
    allocate_via_api("ORD-9999-999")
    assert_response :not_found
    assert response_json["errors"].present?
  end

  # ---- 引当取消 ----

  test "release returns 200 and restores the order to pending" do
    order = orders(:ord_001)
    allocate_via_api(order.order_number)
    assert_response :created
    assert_equal 3, stocks(:a_001).reload.allocated_quantity

    delete api_v1_order_allocations_path(order.order_number), headers: auth_headers, as: :json
    assert_response :success

    body = response_json
    assert_equal "pending", body["status"]
    assert_nil body["warehouse_code"]
    assert_equal [], body["allocations"]

    assert order.reload.pending?
    assert_nil order.warehouse
    assert_equal 0, order.allocations.count
    assert_equal 0, stocks(:a_001).reload.allocated_quantity
  end

  test "release a pending order is conflict" do
    order = orders(:ord_001)
    delete api_v1_order_allocations_path(order.order_number), headers: auth_headers, as: :json
    assert_response :conflict
    assert response_json["errors"].any? { |e| e.include?("引当されていません") }
  end

  test "release a packed order is conflict" do
    order = create_order_with_line(order_number: "API-2026-202",
                                   product: products(:one), quantity: 2)
    OrderAllocator.new(order, warehouse: warehouses(:main)).allocate!
    BoxPacker.new(order.reload).pack!
    assert order.reload.packed?

    delete api_v1_order_allocations_path(order.order_number), headers: auth_headers, as: :json
    assert_response :conflict
    assert order.reload.packed?
    assert_equal 2, stocks(:a_001).reload.allocated_quantity
  end

  test "release a shipped order is conflict" do
    delete api_v1_order_allocations_path(orders(:ord_002).order_number), headers: auth_headers, as: :json
    assert_response :conflict
    assert response_json["errors"].any? { |e| e.include?("出荷済みの注文の引当は取り消せません") }
    assert orders(:ord_002).reload.shipped?
  end

  test "release a cancelled order is conflict" do
    delete api_v1_order_allocations_path(orders(:ord_003).order_number), headers: auth_headers, as: :json
    assert_response :conflict
    assert response_json["errors"].any? { |e| e.include?("キャンセル済みの注文の引当は取り消せません") }
    assert orders(:ord_003).reload.cancelled?
  end

  test "release unknown order is not found" do
    delete api_v1_order_allocations_path("ORD-9999-999"), headers: auth_headers, as: :json
    assert_response :not_found
    assert response_json["errors"].present?
  end
end
