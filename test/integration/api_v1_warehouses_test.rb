# frozen_string_literal: true

require "test_helper"

# 外部連携用の倉庫マスターAPI（/api/v1/warehouses）のリクエストスペック。
# 仕様は docs/specs/warehouse-system/api-masters.md を参照。
class ApiV1WarehousesTest < ActionDispatch::IntegrationTest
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

  # ---- 認証 ----

  test "request without api key is unauthorized" do
    get api_v1_warehouses_path, as: :json
    assert_response :unauthorized
    assert response_json["errors"].present?
  end

  # ---- 一覧 ----

  test "index returns warehouses with pagination" do
    get api_v1_warehouses_path, headers: auth_headers, as: :json
    assert_response :success

    body = response_json
    assert_equal %w[MAIN SUB], body["warehouses"].map { |w| w["code"] }
    assert_equal({ "page" => 1, "total_pages" => 1, "total_count" => 2 }, body["pagination"])
  end

  # ---- 登録 ----

  test "create warehouse returns 201" do
    assert_difference "Warehouse.count", 1 do
      post api_v1_warehouses_path, params: { code: "WEST", name: "西倉庫" },
           headers: auth_headers, as: :json
    end
    assert_response :created
    assert_equal({ "code" => "WEST", "name" => "西倉庫" }, response_json)
  end

  test "create with duplicate code is unprocessable" do
    assert_no_difference "Warehouse.count" do
      post api_v1_warehouses_path, params: { code: "MAIN", name: "重複倉庫" },
           headers: auth_headers, as: :json
    end
    assert_response :unprocessable_entity
    assert response_json["errors"].any? { |e| e.include?("code") }
  end

  test "create without name is unprocessable" do
    assert_no_difference "Warehouse.count" do
      post api_v1_warehouses_path, params: { code: "NONAME" },
           headers: auth_headers, as: :json
    end
    assert_response :unprocessable_entity
    assert response_json["errors"].any? { |e| e.include?("name") }
  end

  # ---- 参照 ----

  test "show returns the warehouse" do
    get api_v1_warehouse_path("MAIN"), headers: auth_headers, as: :json
    assert_response :success
    assert_equal({ "code" => "MAIN", "name" => "メイン倉庫" }, response_json)
  end

  test "show with unknown code is not found" do
    get api_v1_warehouse_path("NOPE"), headers: auth_headers, as: :json
    assert_response :not_found
    assert response_json["errors"].present?
  end

  # ---- 更新 ----

  test "update changes name and ignores code" do
    patch api_v1_warehouse_path("MAIN"),
          params: { code: "CHANGED", name: "本社倉庫" },
          headers: auth_headers, as: :json
    assert_response :success
    assert_equal({ "code" => "MAIN", "name" => "本社倉庫" }, response_json)
    assert_equal "本社倉庫", warehouses(:main).reload.name
  end

  test "update with a blank name is unprocessable" do
    patch api_v1_warehouse_path("MAIN"),
          params: { name: "" },
          headers: auth_headers, as: :json
    assert_response :unprocessable_entity
    assert response_json["errors"].present?
    assert_equal "メイン倉庫", warehouses(:main).reload.name
  end

  test "update unknown warehouse is not found" do
    patch api_v1_warehouse_path("NOPE"),
          params: { name: "誰か" },
          headers: auth_headers, as: :json
    assert_response :not_found
    assert response_json["errors"].present?
  end

  # ---- 削除 ----

  test "delete warehouse without locations removes it" do
    assert_difference "Warehouse.count", -1 do
      delete api_v1_warehouse_path("SUB"), headers: auth_headers, as: :json
    end
    assert_response :success
    assert_equal "SUB", response_json["code"]
  end

  test "delete warehouse with locations is conflict" do
    assert_no_difference "Warehouse.count" do
      delete api_v1_warehouse_path("MAIN"), headers: auth_headers, as: :json
    end
    assert_response :conflict
    assert response_json["errors"].any? { |e| e.include?("ロケーションが存在する倉庫は削除できません") }
  end

  test "delete unknown warehouse is not found" do
    delete api_v1_warehouse_path("NOPE"), headers: auth_headers, as: :json
    assert_response :not_found
    assert response_json["errors"].present?
  end
end
