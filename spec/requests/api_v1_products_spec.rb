# frozen_string_literal: true

require "rails_helper"

# 外部連携用の商品マスターAPI（/api/v1/products）のリクエストスペック。
# 共通契約は spec/support/master_api_examples.rb、仕様は
# docs/specs/warehouse-system/api-masters.md を参照。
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

  let(:model_class) { Product }
  let(:collection_path) { api_v1_products_path }
  let(:collection_key) { "products" }
  let(:index_codes) { %w[SKU-001 SKU-002] }
  let(:create_params) { valid_payload }
  let(:created_code) { "SKU-100" }
  let(:create_extra) do
    lambda {
      expect(response_json["name"]).to eq("連携商品")
      expect(response_json["mail_delivery"]).to eq(true)
      expect(response_json["volume_rate"]).to eq(20)
      expect(response_json["units_per_box"]).to eq(5)
    }
  end
  let(:duplicate_params) { valid_payload(code: "SKU-001") }
  let(:invalid_create_params) { valid_payload.except(:name) }
  let(:invalid_create_errors) { [ "name: can't be blank" ] }
  let(:existing_code) { "SKU-001" }
  let(:existing_name) { "商品A" }
  let(:show_path) { api_v1_product_path("SKU-001") }
  let(:show_extra) do
    lambda {
      expect(response_json["weight_grams"]).to eq(500)
      expect(response_json["volume_rate"]).to be_nil
      expect(response_json["low_stock_threshold"]).to be_nil
      expect(response_json["units_per_box"]).to be_nil
    }
  end
  let(:unknown_show_path) { api_v1_product_path("NO-SUCH-CODE") }
  let(:unknown_show_errors) { [ "商品コード NO-SUCH-CODE の商品が見つかりません" ] }
  let(:update_path) { api_v1_product_path("SKU-001") }
  let(:update_params) { { code: "SKU-XXX", name: "変更後の商品A", volume_rate: 25 } }
  let(:updated_name) { "変更後の商品A" }
  let(:update_extra) do
    lambda {
      expect(response_json["units_per_box"]).to eq(4)
      product = products(:one).reload
      expect(product.code).to eq("SKU-001")
      expect(product.name).to eq("変更後の商品A")
      expect(product.weight_grams).to eq(500)
    }
  end
  let(:unknown_update_path) { api_v1_product_path("NO-SUCH-CODE") }
  let(:unknown_update_errors) { [ "商品コード NO-SUCH-CODE の商品が見つかりません" ] }
  let(:deletable_delete_path) do
    product = Product.create!(code: "SKU-DEL", name: "削除用", category: "雑貨",
                              weight_grams: 100, packing_type: "small")
    api_v1_product_path(product.code)
  end
  let(:deleted_code) { "SKU-DEL" }
  let(:conflict_delete_path) { api_v1_product_path("SKU-001") }
  let(:conflict_errors) do
    [ "注文または在庫が存在する商品は削除できません", "入庫予定が存在する商品は削除できません" ]
  end
  let(:unknown_delete_path) { api_v1_product_path("NO-SUCH-CODE") }
  let(:unknown_delete_errors) { [ "商品コード NO-SUCH-CODE の商品が見つかりません" ] }

  it_behaves_like "master api", "products"

  # ---- 商品固有の検証 ----

  it "create with invalid packing_type is unprocessable" do
    expect {
      post api_v1_products_path, params: valid_payload(packing_type: "huge"),
           headers: auth_headers, as: :json
    }.not_to change { Product.count }
    expect(response).to have_http_status(:unprocessable_entity)
    expect(response_json["errors"]).to eq([ "packing_type: is not included in the list" ])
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

  it "update with invalid value is unprocessable" do
    patch api_v1_product_path("SKU-001"),
          params: { weight_grams: 0 },
          headers: auth_headers, as: :json
    expect(response).to have_http_status(:unprocessable_entity)
    expect(products(:one).reload.weight_grams).to eq(500)
  end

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

  it "create and update round-trip product_plan_code and variant attributes" do
    ProductPlan.create!(code: "2026SS", name: "2026春物", sales_end_on: Date.current - 1)
    post api_v1_products_path,
         params: valid_payload(product_plan_code: "2026SS", sales_code: "SALE-100",
                               color: "赤", size: "M"),
         headers: auth_headers, as: :json
    expect(response).to have_http_status(:created)
    expect(response_json["product_plan_code"]).to eq("2026SS")
    expect(response_json["sales_code"]).to eq("SALE-100")
    expect(response_json["sku"]).to eq("SKU-100")
    expect(response_json["color"]).to eq("赤")
    expect(response_json["size"]).to eq("M")
    expect(response_json["orderable"]).to eq(false)

    patch api_v1_product_path("SKU-100"), params: { product_plan_code: nil },
          headers: auth_headers, as: :json
    expect(response_json["product_plan_code"]).to be_nil
    expect(response_json["orderable"]).to eq(true)

    post api_v1_products_path, params: valid_payload(code: "SKU-101", product_plan_code: "NOPE"),
         headers: auth_headers, as: :json
    expect(response).to have_http_status(:unprocessable_entity)
  end

  it "flags default to false when omitted" do
    post api_v1_products_path, params: valid_payload,
         headers: auth_headers, as: :json
    expect(response_json["fragile"]).to eq(false)
    expect(response_json["hazardous"]).to eq(false)
  end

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

  it "unknown default_supplier_code on update is unprocessable and changes nothing" do
    patch api_v1_product_path("SKU-001"), params: { default_supplier_code: "SUP-404" },
          headers: auth_headers, as: :json
    expect(response).to have_http_status(:unprocessable_entity)
    expect(response_json["errors"]).to eq([ "default_supplier_code: 仕入先コード「SUP-404」が存在しません" ])
    expect(products(:one).reload.default_supplier).to be_nil
  end

  it "default_supplier_code is null when omitted" do
    post api_v1_products_path, params: valid_payload,
         headers: auth_headers, as: :json
    expect(response_json["default_supplier_code"]).to be_nil
  end

  it "price and tax_rate can be set and are returned" do
    post api_v1_products_path, params: valid_payload(price: 1000, tax_rate: 8),
         headers: auth_headers, as: :json
    expect(response).to have_http_status(:created)
    expect(response_json["price"]).to eq(1000)
    expect(response_json["tax_rate"]).to eq(8)

    patch api_v1_product_path("SKU-100"), params: { price: nil },
          headers: auth_headers, as: :json
    expect(response_json["price"]).to be_nil
    expect(response_json["tax_rate"]).to eq(8)
  end

  it "price is null and tax_rate defaults to 10 when omitted" do
    post api_v1_products_path, params: valid_payload,
         headers: auth_headers, as: :json
    expect(response_json["price"]).to be_nil
    expect(response_json["tax_rate"]).to eq(10)
  end
end
