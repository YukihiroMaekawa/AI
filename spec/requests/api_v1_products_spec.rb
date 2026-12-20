# frozen_string_literal: true

require "rails_helper"

# 外部連携用の商品マスターAPI（/api/v1/products）のリクエストスペック。
# 商品はコード・名称・企画のみ、商品特性・商品戸籍は variants 配列。
# 共通契約は spec/support/master_api_examples.rb、仕様は
# docs/specs/warehouse-system/api-masters.md を参照。
RSpec.describe "Api::V1 products" do
  include ApiKeyAuth

  def variant_payload(overrides = {})
    {
      sales_code: "SKU-100", sku: "SKU-100", category: "食品",
      weight_grams: 300, packing_type: "small", packaging_size: 100,
      mail_delivery: true, cool_delivery: false, volume_rate: 20
    }.merge(overrides)
  end

  def valid_payload(variant_overrides = {}, overrides = {})
    { code: "SKU-100", name: "連携商品",
      variants: [ variant_payload(variant_overrides) ] }.merge(overrides)
  end

  def first_variant
    response_json.fetch("variants").first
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
      expect(first_variant["sales_code"]).to eq("SKU-100")
      expect(first_variant["sku"]).to eq("SKU-100")
      expect(first_variant["mail_delivery"]).to eq(true)
      expect(first_variant["volume_rate"]).to eq(20)
      expect(first_variant["packaging_size"]).to eq(100)
      expect(first_variant["units_per_box"]).to eq(5)
    }
  end
  let(:duplicate_params) { valid_payload({}, code: "SKU-001") }
  let(:invalid_create_params) { valid_payload.except(:name) }
  let(:invalid_create_errors) { [ "name: can't be blank" ] }
  let(:existing_code) { "SKU-001" }
  let(:existing_name) { "商品A" }
  let(:show_path) { api_v1_product_path("SKU-001") }
  let(:show_extra) do
    lambda {
      expect(first_variant["weight_grams"]).to eq(500)
      expect(first_variant["volume_rate"]).to be_nil
      expect(first_variant["low_stock_threshold"]).to be_nil
      expect(first_variant["units_per_box"]).to be_nil
    }
  end
  let(:unknown_show_path) { api_v1_product_path("NO-SUCH-CODE") }
  let(:unknown_show_errors) { [ "商品コード NO-SUCH-CODE の商品が見つかりません" ] }
  let(:update_path) { api_v1_product_path("SKU-001") }
  # variants を省略した更新は特性を変更しない
  let(:update_params) { { code: "SKU-XXX", name: "変更後の商品A" } }
  let(:updated_name) { "変更後の商品A" }
  let(:update_extra) do
    lambda {
      product = products(:one).reload
      expect(product.code).to eq("SKU-001")
      expect(product.name).to eq("変更後の商品A")
      expect(product.product_variants.first.product_registry.weight_grams).to eq(500)
    }
  end
  let(:unknown_update_path) { api_v1_product_path("NO-SUCH-CODE") }
  let(:unknown_update_errors) { [ "商品コード NO-SUCH-CODE の商品が見つかりません" ] }
  let(:deletable_delete_path) do
    variant = create_product(code: "SKU-DEL", name: "削除用", category: "雑貨",
                             weight_grams: 100, packing_type: "small")
    api_v1_product_path(variant.product_code)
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

  it "create with multiple variants (color x size) round-trips" do
    post api_v1_products_path,
         params: { code: "0001", name: "洋服", variants: [
           variant_payload(sales_code: "0001-1", sku: "1111", color: "白", size: "100",
                           price: 1000, category: "衣料", volume_rate: 20),
           variant_payload(sales_code: "0001-2", sku: "2222", color: "白", size: "110",
                           price: 1100, category: "衣料", volume_rate: 25, fragile: true,
                           subscription_delivery: true)
         ] },
         headers: auth_headers, as: :json

    expect(response).to have_http_status(:created)
    expect(response_json["variants"].map { |v| [ v["sales_code"], v["sku"], v["price"] ] })
      .to eq([ [ "0001-1", "1111", 1000 ], [ "0001-2", "2222", 1100 ] ])
    expect(response_json["variants"].last["fragile"]).to eq(true)
    expect(response_json["variants"].map { |v| v["subscription_delivery"] })
      .to eq([ false, true ])
  end

  it "creates a ticket product through plan and venue codes" do
    plan = ProductPlan.create!(code: "API-TOUR", name: "夏ツアー",
                               artist: artists(:tour_artist),
                               sales_unit: sales_units(:summer_festival_fc),
                               sales_type: "ticket",
                               ticket_issuance_method: "qr")
    post api_v1_products_path, params: {
      code: "API-TICKET", name: "東京公演", product_plan_code: plan.code,
      venue_code: venues(:tokyo_dome).code,
      variants: [ { sales_code: "API-TICKET-S", sku: "API-TICKET-SKU", ticket_type: "S席",
                    price: 12_000, tax_rate: 10, artist_ticket: true } ]
    }, headers: auth_headers, as: :json

    expect(response).to have_http_status(:created)
    expect(response_json).to include("venue_code" => "VEN-001", "sales_type" => "ticket",
                                     "artist_code" => "ART-001")
    expect(response_json.fetch("variants").first)
      .to include("ticket_type" => "S席", "artist_ticket" => true, "price" => 12_000)
  end

  it "create without variants is unprocessable" do
    expect {
      post api_v1_products_path, params: { code: "SKU-100", name: "連携商品" },
           headers: auth_headers, as: :json
    }.not_to change { Product.count }
    expect(response).to have_http_status(:unprocessable_entity)
    expect(response_json["errors"]).to include("商品特性を1件以上登録してください")
  end

  it "create with invalid packing_type is unprocessable" do
    expect {
      post api_v1_products_path, params: valid_payload(packing_type: "huge"),
           headers: auth_headers, as: :json
    }.not_to change { Product.count }
    expect(response).to have_http_status(:unprocessable_entity)
    expect(response_json["errors"].join).to include("packing_type")
  end

  it "update with variants replaces the variant set matched by sales code or sku" do
    post api_v1_products_path, params: { code: "0001", name: "洋服", variants: [
      variant_payload(sales_code: "0001-1", sku: "1111", color: "白", size: "100"),
      variant_payload(sales_code: "0001-2", sku: "2222", color: "白", size: "110")
    ] }, headers: auth_headers, as: :json
    expect(response).to have_http_status(:created)

    # 0001-1 は販売用商品CD一致で価格更新、0001-2 は省略で削除、0001-3 は追加
    patch api_v1_product_path("0001"), params: { variants: [
      variant_payload(sales_code: "0001-1", sku: "1111", color: "白", size: "100", price: 1500),
      variant_payload(sales_code: "0001-3", sku: "3333", color: "黒", size: "100", price: 1200)
    ] }, headers: auth_headers, as: :json

    expect(response).to have_http_status(:success)
    expect(response_json["variants"].map { |v| [ v["sales_code"], v["price"] ] })
      .to eq([ [ "0001-1", 1500 ], [ "0001-3", 1200 ] ])
    expect(ProductVariant.find_by(sku: "2222")).to be_nil
  end

  it "update with empty variants is unprocessable" do
    patch api_v1_product_path("SKU-001"), params: { variants: [] },
          headers: auth_headers, as: :json
    expect(response).to have_http_status(:unprocessable_entity)
    expect(products(:one).product_variants.count).to eq(1)
  end

  it "create and update accept low_stock_threshold" do
    post api_v1_products_path, params: valid_payload(low_stock_threshold: 12),
         headers: auth_headers, as: :json
    expect(response).to have_http_status(:created)
    expect(first_variant["low_stock_threshold"]).to eq(12)

    patch api_v1_product_path("SKU-100"),
          params: { variants: [ variant_payload(low_stock_threshold: 3) ] },
          headers: auth_headers, as: :json
    expect(response).to have_http_status(:success)
    expect(first_variant["low_stock_threshold"]).to eq(3)
    expect(ProductVariant.find_by!(sku: "SKU-100").product_registry.low_stock_threshold).to eq(3)
  end

  it "create with negative low_stock_threshold is unprocessable" do
    expect {
      post api_v1_products_path, params: valid_payload(low_stock_threshold: -1),
           headers: auth_headers, as: :json
    }.not_to change { Product.count }
    expect(response).to have_http_status(:unprocessable_entity)
  end

  it "update with invalid variant value is unprocessable" do
    patch api_v1_product_path("SKU-001"),
          params: { variants: [ variant_payload(sales_code: "SKU-001", sku: "SKU-001",
                                                weight_grams: 0) ] },
          headers: auth_headers, as: :json
    expect(response).to have_http_status(:unprocessable_entity)
    expect(product_variants(:one).reload.product_registry.weight_grams).to eq(500)
  end

  it "create and update round-trip fragile and hazardous flags" do
    post api_v1_products_path, params: valid_payload(fragile: true, hazardous: true),
         headers: auth_headers, as: :json
    expect(response).to have_http_status(:created)
    expect(first_variant["fragile"]).to eq(true)
    expect(first_variant["hazardous"]).to eq(true)

    patch api_v1_product_path("SKU-100"),
          params: { variants: [ variant_payload(fragile: false, hazardous: true) ] },
          headers: auth_headers, as: :json
    expect(response).to have_http_status(:success)
    expect(first_variant["fragile"]).to eq(false)
    expect(first_variant["hazardous"]).to eq(true)

    get api_v1_product_path("SKU-100"), headers: auth_headers, as: :json
    expect(first_variant["fragile"]).to eq(false)
    expect(first_variant["hazardous"]).to eq(true)
  end

  it "create and update round-trip product_plan_code and variant attributes" do
    ProductPlan.create!(code: "2026SS", name: "2026春物", sales_end_on: Date.current - 1)
    post api_v1_products_path,
         params: valid_payload({ sales_code: "SALE-100", color: "赤", size: "M" },
                               product_plan_code: "2026SS"),
         headers: auth_headers, as: :json
    expect(response).to have_http_status(:created)
    expect(response_json["product_plan_code"]).to eq("2026SS")
    expect(first_variant["sales_code"]).to eq("SALE-100")
    expect(first_variant["sku"]).to eq("SKU-100")
    expect(first_variant["color"]).to eq("赤")
    expect(first_variant["size"]).to eq("M")
    expect(response_json["orderable"]).to eq(false)

    patch api_v1_product_path("SKU-100"), params: { product_plan_code: nil },
          headers: auth_headers, as: :json
    expect(response_json["product_plan_code"]).to be_nil
    expect(response_json["orderable"]).to eq(true)

    post api_v1_products_path,
         params: valid_payload({ sales_code: "SKU-101", sku: "SKU-101" },
                               code: "SKU-101", product_plan_code: "NOPE"),
         headers: auth_headers, as: :json
    expect(response).to have_http_status(:unprocessable_entity)
  end

  it "flags default to false when omitted" do
    post api_v1_products_path, params: valid_payload,
         headers: auth_headers, as: :json
    expect(first_variant["fragile"]).to eq(false)
    expect(first_variant["hazardous"]).to eq(false)
  end

  it "create and update round-trip default_supplier_code, and null clears it" do
    post api_v1_products_path, params: valid_payload(default_supplier_code: "SUP-001"),
         headers: auth_headers, as: :json
    expect(response).to have_http_status(:created)
    expect(first_variant["default_supplier_code"]).to eq("SUP-001")

    patch api_v1_product_path("SKU-100"),
          params: { variants: [ variant_payload(default_supplier_code: "SUP-002") ] },
          headers: auth_headers, as: :json
    expect(first_variant["default_supplier_code"]).to eq("SUP-002")

    patch api_v1_product_path("SKU-100"),
          params: { variants: [ variant_payload(default_supplier_code: nil) ] },
          headers: auth_headers, as: :json
    expect(first_variant["default_supplier_code"]).to be_nil
    expect(ProductVariant.find_by!(sku: "SKU-100").product_registry.default_supplier).to be_nil
  end

  it "unknown default_supplier_code is unprocessable" do
    post api_v1_products_path, params: valid_payload(default_supplier_code: "SUP-404"),
         headers: auth_headers, as: :json
    expect(response).to have_http_status(:unprocessable_entity)
    expect(response_json["errors"])
      .to eq([ "variants[0].default_supplier_code: 仕入先コード「SUP-404」が存在しません" ])
  end

  it "default_supplier_code is null when omitted" do
    post api_v1_products_path, params: valid_payload,
         headers: auth_headers, as: :json
    expect(first_variant["default_supplier_code"]).to be_nil
  end

  it "price and tax_rate can be set and are returned" do
    post api_v1_products_path, params: valid_payload(price: 1000, tax_rate: 8),
         headers: auth_headers, as: :json
    expect(response).to have_http_status(:created)
    expect(first_variant["price"]).to eq(1000)
    expect(first_variant["tax_rate"]).to eq(8)

    patch api_v1_product_path("SKU-100"),
          params: { variants: [ variant_payload(price: nil, tax_rate: 8) ] },
          headers: auth_headers, as: :json
    expect(first_variant["price"]).to be_nil
    expect(first_variant["tax_rate"]).to eq(8)
  end

  it "price is null and tax_rate defaults to 10 when omitted" do
    post api_v1_products_path, params: valid_payload,
         headers: auth_headers, as: :json
    expect(first_variant["price"]).to be_nil
    expect(first_variant["tax_rate"]).to eq(10)
  end
end
