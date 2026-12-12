# frozen_string_literal: true

require "rails_helper"

# 外部連携用の商品マスターAPI（/api/v1/products）のリクエストスペック。
# 仕様は docs/specs/warehouse-system/api-masters.md を参照。
RSpec.describe "Api::V1 products" do
  include ApiKeyAuth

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

  # ---- 認証 ----

  it "request without api key is unauthorized" do
    get api_v1_products_path, as: :json
    expect(response).to have_http_status(:unauthorized)
    expect(response_json["errors"]).to eq([ "認証に失敗しました" ])
  end

  # ---- 一覧 ----

  it "index returns products with pagination" do
    get api_v1_products_path, headers: auth_headers, as: :json
    expect(response).to have_http_status(:success)

    body = response_json
    expect(body["products"].map { |p| p["code"] }).to eq(%w[SKU-001 SKU-002])
    expect(body["pagination"]).to eq({ "page" => 1, "total_pages" => 1, "total_count" => 2 })
  end

  # ---- 登録 ----

  it "create product returns 201 with derived units_per_box" do
    expect {
      post api_v1_products_path, params: valid_payload, headers: auth_headers, as: :json
    }.to change { Product.count }.by(1)
    expect(response).to have_http_status(:created)

    body = response_json
    expect(body["code"]).to eq("SKU-100")
    expect(body["name"]).to eq("連携商品")
    expect(body["mail_delivery"]).to eq(true)
    expect(body["volume_rate"]).to eq(20)
    expect(body["units_per_box"]).to eq(5)
  end

  it "create with duplicate code is unprocessable" do
    expect {
      post api_v1_products_path, params: valid_payload(code: "SKU-001"),
           headers: auth_headers, as: :json
    }.not_to change { Product.count }
    expect(response).to have_http_status(:unprocessable_entity)
    expect(response_json["errors"]).to eq([ "code: has already been taken" ])
  end

  it "create without required fields is unprocessable" do
    payload = valid_payload
    payload.delete(:name)
    expect {
      post api_v1_products_path, params: payload, headers: auth_headers, as: :json
    }.not_to change { Product.count }
    expect(response).to have_http_status(:unprocessable_entity)
    expect(response_json["errors"]).to eq([ "name: can't be blank" ])
  end

  it "create with invalid packing_type is unprocessable" do
    expect {
      post api_v1_products_path, params: valid_payload(packing_type: "huge"),
           headers: auth_headers, as: :json
    }.not_to change { Product.count }
    expect(response).to have_http_status(:unprocessable_entity)
    expect(response_json["errors"]).to eq([ "packing_type: is not included in the list" ])
  end

  # ---- 参照 ----

  it "show returns the product" do
    get api_v1_product_path("SKU-001"), headers: auth_headers, as: :json
    expect(response).to have_http_status(:success)

    body = response_json
    expect(body["code"]).to eq("SKU-001")
    expect(body["name"]).to eq("商品A")
    expect(body["weight_grams"]).to eq(500)
    expect(body["volume_rate"]).to be_nil
    expect(body["low_stock_threshold"]).to be_nil
    expect(body["units_per_box"]).to be_nil
  end

  it "create and update accept low_stock_threshold" do
    post api_v1_products_path, params: valid_payload(low_stock_threshold: 12),
         headers: auth_headers, as: :json
    expect(response).to have_http_status(:created)
    expect(response_json["low_stock_threshold"]).to eq(12)

    patch api_v1_product_path("SKU-100"),
          params: { low_stock_threshold: 3 },
          headers: auth_headers, as: :json
    expect(response).to have_http_status(:success)
    expect(response_json["low_stock_threshold"]).to eq(3)
    expect(Product.find_by(code: "SKU-100").low_stock_threshold).to eq(3)
  end

  it "create with negative low_stock_threshold is unprocessable" do
    expect {
      post api_v1_products_path, params: valid_payload(low_stock_threshold: -1),
           headers: auth_headers, as: :json
    }.not_to change { Product.count }
    expect(response).to have_http_status(:unprocessable_entity)
  end

  it "show with unknown code is not found" do
    get api_v1_product_path("NO-SUCH-CODE"), headers: auth_headers, as: :json
    expect(response).to have_http_status(:not_found)
    expect(response_json["errors"]).to eq([ "商品コード NO-SUCH-CODE の商品が見つかりません" ])
  end

  # ---- 更新 ----

  it "update changes only sent fields and ignores code" do
    product = products(:one)
    patch api_v1_product_path(product.code),
          params: { code: "SKU-XXX", name: "変更後の商品A", volume_rate: 25 },
          headers: auth_headers, as: :json
    expect(response).to have_http_status(:success)

    body = response_json
    expect(body["code"]).to eq("SKU-001")
    expect(body["name"]).to eq("変更後の商品A")
    expect(body["units_per_box"]).to eq(4)

    product.reload
    expect(product.code).to eq("SKU-001")
    expect(product.name).to eq("変更後の商品A")
    expect(product.weight_grams).to eq(500)
  end

  it "update with invalid value is unprocessable" do
    patch api_v1_product_path("SKU-001"),
          params: { weight_grams: 0 },
          headers: auth_headers, as: :json
    expect(response).to have_http_status(:unprocessable_entity)
    expect(products(:one).reload.weight_grams).to eq(500)
  end

  it "update unknown product is not found" do
    patch api_v1_product_path("NO-SUCH-CODE"),
          params: { name: "誰か" },
          headers: auth_headers, as: :json
    expect(response).to have_http_status(:not_found)
    expect(response_json["errors"]).to eq([ "商品コード NO-SUCH-CODE の商品が見つかりません" ])
  end

  # ---- 削除 ----

  it "delete unused product removes it" do
    product = Product.create!(code: "SKU-DEL", name: "削除用", category: "雑貨",
                              weight_grams: 100, packing_type: "small")
    expect {
      delete api_v1_product_path(product.code), headers: auth_headers, as: :json
    }.to change { Product.count }.by(-1)
    expect(response).to have_http_status(:success)
    expect(response_json["code"]).to eq("SKU-DEL")
  end

  it "delete product used by stocks and order lines is conflict" do
    expect {
      delete api_v1_product_path("SKU-001"), headers: auth_headers, as: :json
    }.not_to change { Product.count }
    expect(response).to have_http_status(:conflict)
    expect(response_json["errors"]).to eq([ "注文または在庫が存在する商品は削除できません", "入庫予定が存在する商品は削除できません" ])
  end

  it "delete unknown product is not found" do
    delete api_v1_product_path("NO-SUCH-CODE"), headers: auth_headers, as: :json
    expect(response).to have_http_status(:not_found)
    expect(response_json["errors"]).to eq([ "商品コード NO-SUCH-CODE の商品が見つかりません" ])
  end
  # ---- 取扱フラグ（割れ物・危険物） ----

  it "create and update round-trip fragile and hazardous flags" do
    post api_v1_products_path, params: valid_payload(fragile: true, hazardous: true),
         headers: auth_headers, as: :json
    expect(response).to have_http_status(:created)
    expect(response_json["fragile"]).to eq(true)
    expect(response_json["hazardous"]).to eq(true)

    patch api_v1_product_path("SKU-100"), params: { fragile: false },
          headers: auth_headers, as: :json
    expect(response).to have_http_status(:success)
    expect(response_json["fragile"]).to eq(false)
    expect(response_json["hazardous"]).to eq(true)

    get api_v1_product_path("SKU-100"), headers: auth_headers, as: :json
    expect(response_json["fragile"]).to eq(false)
    expect(response_json["hazardous"]).to eq(true)
  end

  it "flags default to false when omitted" do
    post api_v1_products_path, params: valid_payload,
         headers: auth_headers, as: :json
    expect(response_json["fragile"]).to eq(false)
    expect(response_json["hazardous"]).to eq(false)
  end

  # ---- 既定仕入先 ----

  it "create and update round-trip default_supplier_code, and null clears it" do
    post api_v1_products_path, params: valid_payload(default_supplier_code: "SUP-001"),
         headers: auth_headers, as: :json
    expect(response).to have_http_status(:created)
    expect(response_json["default_supplier_code"]).to eq("SUP-001")

    patch api_v1_product_path("SKU-100"), params: { default_supplier_code: "SUP-002" },
          headers: auth_headers, as: :json
    expect(response_json["default_supplier_code"]).to eq("SUP-002")

    patch api_v1_product_path("SKU-100"), params: { default_supplier_code: nil },
          headers: auth_headers, as: :json
    expect(response_json["default_supplier_code"]).to be_nil
    expect(Product.find_by!(code: "SKU-100").default_supplier).to be_nil
  end

  it "unknown default_supplier_code is unprocessable" do
    post api_v1_products_path, params: valid_payload(default_supplier_code: "SUP-404"),
         headers: auth_headers, as: :json
    expect(response).to have_http_status(:unprocessable_entity)
    expect(response_json["errors"]).to eq([ "default_supplier_code: 仕入先コード「SUP-404」が存在しません" ])
  end

  it "default_supplier_code is null when omitted" do
    post api_v1_products_path, params: valid_payload,
         headers: auth_headers, as: :json
    expect(response_json["default_supplier_code"]).to be_nil
  end
end
