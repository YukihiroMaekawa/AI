# frozen_string_literal: true

require "test_helper"

# 外部連携用の商品マスターAPI（/api/v1/products）のリクエストスペック。
# 仕様は docs/specs/warehouse-system/api-masters.md を参照。
class ApiV1ProductsTest < ActionDispatch::IntegrationTest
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

  def valid_payload(overrides = {})
    {
      code: "SKU-100",
      name: "連携商品",
      category: "食品",
      weight_grams: 300,
      packing_type: "small",
      mail_delivery: true,
      cool_delivery: false,
      volume_rate: 20
    }.merge(overrides)
  end

  def response_json
    JSON.parse(response.body)
  end

  # ---- 認証 ----

  test "request without api key is unauthorized" do
    get api_v1_products_path, as: :json
    assert_response :unauthorized
    assert response_json["errors"].present?
  end

  # ---- 一覧 ----

  test "index returns products with pagination" do
    get api_v1_products_path, headers: auth_headers, as: :json
    assert_response :success

    body = response_json
    assert_equal %w[SKU-001 SKU-002], body["products"].map { |p| p["code"] }
    assert_equal({ "page" => 1, "total_pages" => 1, "total_count" => 2 }, body["pagination"])
  end

  # ---- 登録 ----

  test "create product returns 201 with derived units_per_box" do
    assert_difference "Product.count", 1 do
      post api_v1_products_path, params: valid_payload, headers: auth_headers, as: :json
    end
    assert_response :created

    body = response_json
    assert_equal "SKU-100", body["code"]
    assert_equal "連携商品", body["name"]
    assert_equal true, body["mail_delivery"]
    assert_equal 20, body["volume_rate"]
    assert_equal 5, body["units_per_box"]
  end

  test "create with duplicate code is unprocessable" do
    assert_no_difference "Product.count" do
      post api_v1_products_path, params: valid_payload(code: "SKU-001"),
           headers: auth_headers, as: :json
    end
    assert_response :unprocessable_entity
    assert response_json["errors"].any? { |e| e.include?("code") }
  end

  test "create without required fields is unprocessable" do
    payload = valid_payload
    payload.delete(:name)
    assert_no_difference "Product.count" do
      post api_v1_products_path, params: payload, headers: auth_headers, as: :json
    end
    assert_response :unprocessable_entity
    assert response_json["errors"].any? { |e| e.include?("name") }
  end

  test "create with invalid packing_type is unprocessable" do
    assert_no_difference "Product.count" do
      post api_v1_products_path, params: valid_payload(packing_type: "huge"),
           headers: auth_headers, as: :json
    end
    assert_response :unprocessable_entity
    assert response_json["errors"].any? { |e| e.include?("packing_type") }
  end

  # ---- 参照 ----

  test "show returns the product" do
    get api_v1_product_path("SKU-001"), headers: auth_headers, as: :json
    assert_response :success

    body = response_json
    assert_equal "SKU-001", body["code"]
    assert_equal "商品A", body["name"]
    assert_equal 500, body["weight_grams"]
    assert_nil body["volume_rate"]
    assert_nil body["units_per_box"]
  end

  test "show with unknown code is not found" do
    get api_v1_product_path("NO-SUCH-CODE"), headers: auth_headers, as: :json
    assert_response :not_found
    assert response_json["errors"].present?
  end

  # ---- 更新 ----

  test "update changes only sent fields and ignores code" do
    product = products(:one)
    patch api_v1_product_path(product.code),
          params: { code: "SKU-XXX", name: "変更後の商品A", volume_rate: 25 },
          headers: auth_headers, as: :json
    assert_response :success

    body = response_json
    assert_equal "SKU-001", body["code"]
    assert_equal "変更後の商品A", body["name"]
    assert_equal 4, body["units_per_box"]

    product.reload
    assert_equal "SKU-001", product.code
    assert_equal "変更後の商品A", product.name
    assert_equal 500, product.weight_grams
  end

  test "update with invalid value is unprocessable" do
    patch api_v1_product_path("SKU-001"),
          params: { weight_grams: 0 },
          headers: auth_headers, as: :json
    assert_response :unprocessable_entity
    assert_equal 500, products(:one).reload.weight_grams
  end

  test "update unknown product is not found" do
    patch api_v1_product_path("NO-SUCH-CODE"),
          params: { name: "誰か" },
          headers: auth_headers, as: :json
    assert_response :not_found
    assert response_json["errors"].present?
  end

  # ---- 削除 ----

  test "delete unused product removes it" do
    product = Product.create!(code: "SKU-DEL", name: "削除用", category: "雑貨",
                              weight_grams: 100, packing_type: "small")
    assert_difference "Product.count", -1 do
      delete api_v1_product_path(product.code), headers: auth_headers, as: :json
    end
    assert_response :success
    assert_equal "SKU-DEL", response_json["code"]
  end

  test "delete product used by stocks and order lines is conflict" do
    assert_no_difference "Product.count" do
      delete api_v1_product_path("SKU-001"), headers: auth_headers, as: :json
    end
    assert_response :conflict
    assert response_json["errors"].any? { |e| e.include?("削除できません") }
  end

  test "delete unknown product is not found" do
    delete api_v1_product_path("NO-SUCH-CODE"), headers: auth_headers, as: :json
    assert_response :not_found
    assert response_json["errors"].present?
  end
end
