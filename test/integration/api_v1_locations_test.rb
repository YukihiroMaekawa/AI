# frozen_string_literal: true

require "test_helper"

# 外部連携用のロケーションマスターAPI
# （/api/v1/warehouses/:warehouse_code/locations）のリクエストスペック。
# 仕様は docs/specs/warehouse-system/api-masters.md を参照。
class ApiV1LocationsTest < ActionDispatch::IntegrationTest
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
    get api_v1_warehouse_locations_path("MAIN"), as: :json
    assert_response :unauthorized
    assert response_json["errors"].present?
  end

  # ---- 一覧 ----

  test "index returns locations of the warehouse with pagination" do
    get api_v1_warehouse_locations_path("MAIN"), headers: auth_headers, as: :json
    assert_response :success

    body = response_json
    assert_equal %w[A001 A002], body["locations"].map { |l| l["code"] }
    assert_equal "MAIN", body["locations"].first["warehouse_code"]
    assert_equal({ "page" => 1, "total_pages" => 1, "total_count" => 2 }, body["pagination"])
  end

  test "index with unknown warehouse is not found" do
    get api_v1_warehouse_locations_path("NOPE"), headers: auth_headers, as: :json
    assert_response :not_found
    assert response_json["errors"].present?
  end

  # ---- 登録 ----

  test "create location returns 201" do
    assert_difference "Location.count", 1 do
      post api_v1_warehouse_locations_path("MAIN"),
           params: { code: "B001", name: "第3倉庫" },
           headers: auth_headers, as: :json
    end
    assert_response :created

    body = response_json
    assert_equal "B001", body["code"]
    assert_equal "MAIN", body["warehouse_code"]
    assert_equal warehouses(:main), Location.find_by!(code: "B001").warehouse
  end

  test "create with duplicate code in same warehouse is unprocessable" do
    assert_no_difference "Location.count" do
      post api_v1_warehouse_locations_path("MAIN"),
           params: { code: "A001", name: "重複ロケーション" },
           headers: auth_headers, as: :json
    end
    assert_response :unprocessable_entity
    assert response_json["errors"].any? { |e| e.include?("code") }
  end

  test "create with same code in another warehouse succeeds" do
    assert_difference "Location.count", 1 do
      post api_v1_warehouse_locations_path("SUB"),
           params: { code: "A001", name: "サブ倉庫の第1倉庫" },
           headers: auth_headers, as: :json
    end
    assert_response :created
    assert_equal "SUB", response_json["warehouse_code"]
  end

  test "create without name is unprocessable" do
    assert_no_difference "Location.count" do
      post api_v1_warehouse_locations_path("MAIN"),
           params: { code: "B002" },
           headers: auth_headers, as: :json
    end
    assert_response :unprocessable_entity
    assert response_json["errors"].any? { |e| e.include?("name") }
  end

  # ---- 参照 ----

  test "show returns the location" do
    get api_v1_warehouse_location_path("MAIN", "A001"), headers: auth_headers, as: :json
    assert_response :success

    body = response_json
    assert_equal "A001", body["code"]
    assert_equal "第1倉庫", body["name"]
    assert_equal "MAIN", body["warehouse_code"]
  end

  test "show location under another warehouse is not found" do
    get api_v1_warehouse_location_path("SUB", "A001"), headers: auth_headers, as: :json
    assert_response :not_found
    assert response_json["errors"].present?
  end

  # ---- 更新 ----

  test "update changes name and ignores code" do
    patch api_v1_warehouse_location_path("MAIN", "A001"),
          params: { code: "ZZZ", name: "第1倉庫（改）" },
          headers: auth_headers, as: :json
    assert_response :success

    body = response_json
    assert_equal "A001", body["code"]
    assert_equal "第1倉庫（改）", body["name"]
    assert_equal "第1倉庫（改）", locations(:a001).reload.name
  end

  test "update with a blank name is unprocessable" do
    patch api_v1_warehouse_location_path("MAIN", "A001"),
          params: { name: "" },
          headers: auth_headers, as: :json
    assert_response :unprocessable_entity
    assert response_json["errors"].present?
    assert_equal "第1倉庫", locations(:a001).reload.name
  end

  test "update location under another warehouse is not found" do
    patch api_v1_warehouse_location_path("SUB", "A001"),
          params: { name: "変更不可" },
          headers: auth_headers, as: :json
    assert_response :not_found
    assert response_json["errors"].present?
  end

  # ---- 削除 ----

  test "delete location without shelves removes it" do
    location = Location.create!(warehouse: warehouses(:main), code: "DEL", name: "削除用")
    assert_difference "Location.count", -1 do
      delete api_v1_warehouse_location_path("MAIN", location.code),
             headers: auth_headers, as: :json
    end
    assert_response :success
    assert_equal "DEL", response_json["code"]
  end

  test "delete location with shelves is conflict" do
    assert_no_difference "Location.count" do
      delete api_v1_warehouse_location_path("MAIN", "A001"),
             headers: auth_headers, as: :json
    end
    assert_response :conflict
    assert response_json["errors"].any? { |e| e.include?("棚が存在するロケーションは削除できません") }
  end

  test "delete unknown location is not found" do
    delete api_v1_warehouse_location_path("MAIN", "NOPE"), headers: auth_headers, as: :json
    assert_response :not_found
    assert response_json["errors"].present?
  end
end
