# frozen_string_literal: true

require "test_helper"

# 外部連携用の棚マスターAPI
# （/api/v1/warehouses/:warehouse_code/locations/:location_code/shelves）
# のリクエストスペック。
# 仕様は docs/specs/warehouse-system/api-masters.md を参照。
class ApiV1ShelvesTest < ActionDispatch::IntegrationTest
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

  def shelves_path(warehouse_code = "MAIN", location_code = "A001")
    api_v1_warehouse_location_shelves_path(warehouse_code, location_code)
  end

  def shelf_path(warehouse_code, location_code, code)
    api_v1_warehouse_location_shelf_path(warehouse_code, location_code, code)
  end

  # ---- 認証 ----

  test "request without api key is unauthorized" do
    get shelves_path, as: :json
    assert_response :unauthorized
    assert response_json["errors"].present?
  end

  # ---- 一覧 ----

  test "index returns shelves of the location with pagination" do
    get shelves_path, headers: auth_headers, as: :json
    assert_response :success

    body = response_json
    assert_equal %w[001 002], body["shelves"].map { |s| s["code"] }
    assert_equal "MAIN", body["shelves"].first["warehouse_code"]
    assert_equal "A001", body["shelves"].first["location_code"]
    assert_equal({ "page" => 1, "total_pages" => 1, "total_count" => 2 }, body["pagination"])
  end

  test "index under location of another warehouse is not found" do
    get shelves_path("SUB", "A001"), headers: auth_headers, as: :json
    assert_response :not_found
    assert response_json["errors"].present?
  end

  test "index with unknown warehouse is not found" do
    get shelves_path("NOPE", "A001"), headers: auth_headers, as: :json
    assert_response :not_found
    assert response_json["errors"].any? { |e| e.include?("NOPE") }
  end

  # ---- 登録 ----

  test "create shelf returns 201" do
    assert_difference "Shelf.count", 1 do
      post shelves_path, params: { code: "003", name: "中段" },
           headers: auth_headers, as: :json
    end
    assert_response :created

    body = response_json
    assert_equal "003", body["code"]
    assert_equal "中段", body["name"]
    assert_equal "A001", body["location_code"]
  end

  test "create with duplicate code in same location is unprocessable" do
    assert_no_difference "Shelf.count" do
      post shelves_path, params: { code: "001", name: "重複棚" },
           headers: auth_headers, as: :json
    end
    assert_response :unprocessable_entity
    assert response_json["errors"].any? { |e| e.include?("code") }
  end

  test "create with same code in another location succeeds" do
    assert_difference "Shelf.count", 1 do
      post shelves_path("MAIN", "A002"), params: { code: "002", name: "別ロケの棚" },
           headers: auth_headers, as: :json
    end
    assert_response :created
    assert_equal "A002", response_json["location_code"]
  end

  test "create without code is unprocessable" do
    assert_no_difference "Shelf.count" do
      post shelves_path, params: { name: "コードなし" },
           headers: auth_headers, as: :json
    end
    assert_response :unprocessable_entity
    assert response_json["errors"].any? { |e| e.include?("code") }
  end

  # ---- 参照 ----

  test "show returns the shelf" do
    get shelf_path("MAIN", "A001", "001"), headers: auth_headers, as: :json
    assert_response :success

    body = response_json
    assert_equal "001", body["code"]
    assert_equal "上段", body["name"]
    assert_equal "MAIN", body["warehouse_code"]
    assert_equal "A001", body["location_code"]
  end

  test "show shelf under another location is not found" do
    # 棚コード 002 は A001 にだけ存在する
    get shelf_path("MAIN", "A002", "002"), headers: auth_headers, as: :json
    assert_response :not_found
    assert response_json["errors"].present?
  end

  # ---- 更新 ----

  test "update changes name and ignores code" do
    patch shelf_path("MAIN", "A001", "001"),
          params: { code: "999", name: "最上段" },
          headers: auth_headers, as: :json
    assert_response :success

    body = response_json
    assert_equal "001", body["code"]
    assert_equal "最上段", body["name"]
    assert_equal "最上段", shelves(:a001_001).reload.name
  end

  test "update shelf under another location is not found" do
    patch shelf_path("MAIN", "A002", "002"),
          params: { name: "変更不可" },
          headers: auth_headers, as: :json
    assert_response :not_found
    assert response_json["errors"].present?
  end

  # ---- 削除 ----

  test "delete shelf without stocks removes it" do
    shelf = Shelf.create!(location: locations(:a001), code: "DEL", name: "削除用")
    assert_difference "Shelf.count", -1 do
      delete shelf_path("MAIN", "A001", shelf.code), headers: auth_headers, as: :json
    end
    assert_response :success
    assert_equal "DEL", response_json["code"]
  end

  test "delete shelf with stocks is conflict" do
    assert_no_difference "Shelf.count" do
      delete shelf_path("MAIN", "A001", "001"), headers: auth_headers, as: :json
    end
    assert_response :conflict
    assert response_json["errors"].any? { |e| e.include?("在庫が存在する棚は削除できません") }
  end

  test "delete unknown shelf is not found" do
    delete shelf_path("MAIN", "A001", "NOPE"), headers: auth_headers, as: :json
    assert_response :not_found
    assert response_json["errors"].present?
  end
end
