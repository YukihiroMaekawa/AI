# frozen_string_literal: true

require "rails_helper"

RSpec.describe "Products" do
  def variant_params(code, variant: {}, registry: {})
    {
      sales_code: code, sku: code, color: "", size: "", price: "", tax_rate: 10,
      product_registry_attributes: {
        category: "食品", weight_grams: 100, packing_type: "small",
        mail_delivery: false, cool_delivery: false, hazardous: false, fragile: false,
        volume_rate: "", low_stock_threshold: "", default_supplier_id: "", coupon: false,
        subscription_delivery: false
      }.merge(registry)
    }.merge(variant)
  end

  def product_params(code, name, variant: {}, registry: {}, variants: nil)
    {
      code: code, name: name, product_plan_id: "",
      product_variants_attributes: variants || [
        variant_params(code, variant: variant, registry: registry)
      ]
    }
  end

  def existing_variant_params(product, variant: {}, registry: {})
    current = product.product_variants.first
    variant_params(current.sales_code, variant: variant, registry: registry).merge(
      id: current.id, sku: current.sku, color: current.color || "", size: current.size || "",
      price: current.price || "", tax_rate: current.tax_rate,
      product_registry_attributes: {
        id: current.product_registry.id,
        category: current.product_registry.category,
        weight_grams: current.product_registry.weight_grams,
        packing_type: current.product_registry.packing_type,
        mail_delivery: current.product_registry.mail_delivery,
        cool_delivery: current.product_registry.cool_delivery,
        hazardous: current.product_registry.hazardous?,
        fragile: current.product_registry.fragile?,
        volume_rate: current.product_registry.volume_rate || "",
        low_stock_threshold: current.product_registry.low_stock_threshold || "",
        default_supplier_id: current.product_registry.default_supplier_id || "",
        coupon: current.product_registry.coupon?,
        subscription_delivery: current.product_registry.subscription_delivery?
      }.merge(registry)
    ).merge(variant)
  end

  it "index lists products with their variants" do
    get products_path
    expect(response).to have_http_status(:success)
    expect(response.body).to include("SKU-001")
    expect(response.body).to include("商品A")
    expect(inertia_props.fetch("products").first.fetch("variants").first.fetch("sku"))
      .to eq("SKU-001")
  end

  it "index can be filtered by code, sales code, sku, name and category" do
    get products_path, params: { code: "SKU-001" }
    expect(response).to have_http_status(:success)
    expect(response.body).to include("SKU-001")
    expect(response.body).not_to include("SKU-002")

    get products_path, params: { category: "日用品" }
    expect(response.body).to include("SKU-002")
    expect(response.body).not_to include("SKU-001")
  end

  it "create with valid params creates product, variant and registry" do
    expect {
      post products_path, params: { product: product_params("0001", "洋服", variants: [
        variant_params("0001-1", variant: { sku: "1111", color: "白", size: "100", price: 1000 },
                                 registry: { category: "衣料", volume_rate: 20 }),
        variant_params("0001-2", variant: { sku: "2222", color: "白", size: "110", price: 1100 },
                                 registry: { category: "衣料", volume_rate: 25, fragile: true,
                                 subscription_delivery: true })
      ]) }
    }.to change { Product.count }.by(1)
      .and change { ProductVariant.count }.by(2)
      .and change { ProductRegistry.count }.by(2)
    expect(response).to redirect_to(products_path)

    product = Product.find_by!(code: "0001")
    expect(product.name).to eq("洋服")
    expect(product.product_variants.map { |v| [ v.sales_code, v.sku, v.price, v.product_registry.volume_rate ] })
      .to eq([ [ "0001-1", "1111", 1000, 20 ], [ "0001-2", "2222", 1100, 25 ] ])
    expect(product.product_variants.map { |v| v.product_registry.subscription_delivery? })
      .to eq([ false, true ])
  end

  it "creates a ticket product with venue, ticket type and ticket price" do
    plan = ProductPlan.create!(code: "TICKET-PLAN", name: "夏ツアー",
                               artist: artists(:tour_artist),
                               sales_unit: sales_units(:summer_festival_fc),
                               sales_type: "ticket",
                               ticket_issuance_method: "qr")
    post products_path, params: { product: {
      code: "TICKET-PRODUCT", name: "東京公演 8月1日", product_plan_id: plan.id,
      venue_id: venues(:tokyo_dome).id,
      product_variants_attributes: [ {
        sales_code: "TICKET-S", sku: "TICKET-SKU", ticket_type: "S席", price: 12_000,
        tax_rate: 10, product_registry_attributes: { artist_ticket: true }
      } ]
    } }

    product = Product.find_by!(code: "TICKET-PRODUCT")
    variant = product.product_variants.first
    expect(response).to redirect_to(products_path)
    expect(product.venue).to eq(venues(:tokyo_dome))
    expect(variant).to have_attributes(ticket_type: "S席", price: 12_000)
    expect(variant.product_registry).to have_attributes(artist_ticket: true, category: nil)
  end

  it "accepts supported packaging size categories on the product registry" do
    post products_path, params: { product: product_params(
      "SKU-SIZE", "サイズ区分商品", registry: { packaging_size: 200 }
    ) }

    registry = Product.find_by!(code: "SKU-SIZE").product_variants.first.product_registry
    expect(registry.packaging_size).to eq(200)
  end

  it "rejects unsupported packaging size categories" do
    expect {
      post products_path, params: { product: product_params(
        "SKU-BAD-SIZE", "不正サイズ", registry: { packaging_size: 150 }
      ) }
    }.not_to change(Product, :count)
  end

  it "create and update accept low_stock_threshold, negative is rejected" do
    post products_path, params: { product: product_params(
      "SKU-210", "下限あり商品", registry: { low_stock_threshold: 8 }
    ) }
    product = Product.find_by!(code: "SKU-210")
    expect(product.product_variants.first.product_registry.low_stock_threshold).to eq(8)

    patch product_path(product), params: { product: {
      name: product.name,
      product_variants_attributes: [
        existing_variant_params(product, registry: { low_stock_threshold: "" })
      ]
    } }
    expect(product.product_variants.first.reload.product_registry.low_stock_threshold).to be_nil

    patch product_path(product), params: { product: {
      name: product.name,
      product_variants_attributes: [
        existing_variant_params(product, registry: { low_stock_threshold: -1 })
      ]
    } }
    expect(product.product_variants.first.reload.product_registry.low_stock_threshold).to be_nil
  end

  it "create with duplicate code does not save" do
    expect {
      post products_path, params: { product: product_params("SKU-001", "重複") }
    }.not_to change { Product.count }
  end

  it "update changes attributes but not code" do
    product = products(:one)
    patch product_path(product), params: { product: {
      code: "CHANGED", name: "変更後",
      product_variants_attributes: [
        existing_variant_params(product, registry: { category: "日用品", weight_grams: 900,
                                                     packing_type: "fragile" })
      ]
    } }
    expect(response).to redirect_to(products_path)
    product.reload
    expect(product.code).to eq("SKU-001")
    expect(product.name).to eq("変更後")
    expect(product.product_variants.first.product_registry.weight_grams).to eq(900)
  end

  it "update with invalid params does not save" do
    product = products(:one)
    patch product_path(product), params: { product: {
      name: "変更後",
      product_variants_attributes: [
        existing_variant_params(product, registry: { category: "日用品", weight_grams: 0,
                                                     packing_type: "fragile" })
      ]
    } }
    expect(response).to redirect_to(edit_product_path(product))
    product.reload
    expect(product.name).to eq("商品A")
    expect(product.product_variants.first.product_registry.weight_grams).to eq(500)
  end

  it "destroy removes the product, variants and registries" do
    variant = create_product(code: "SKU-DEL", name: "削除用", category: "食品",
                             weight_grams: 10, packing_type: "small")
    expect {
      delete product_path(variant.product)
    }.to change { Product.count }.by(-1)
      .and change { ProductVariant.count }.by(-1)
      .and change { ProductRegistry.count }.by(-1)
    expect(response).to redirect_to(products_path)
  end

  it "create and update accept fragile and hazardous flags on the registry" do
    post products_path, params: { product: product_params(
      "SKU-220", "取扱あり商品", registry: { fragile: true, hazardous: true }
    ) }
    product = Product.find_by!(code: "SKU-220")
    expect(product.product_variants.first.product_registry.fragile?).to be(true)
    expect(product.product_variants.first.product_registry.hazardous?).to be(true)

    patch product_path(product), params: { product: {
      name: product.name,
      product_variants_attributes: [
        existing_variant_params(product, registry: { fragile: false, hazardous: false })
      ]
    } }
    variant = product.product_variants.first.reload
    expect(variant.product_registry.fragile?).to be(false)
    expect(variant.product_registry.hazardous?).to be(false)
  end

  it "index can be filtered by fragile, hazardous and coupon flags" do
    create_product(code: "SKU-FRA", name: "割れ物商品", category: "雑貨",
                   weight_grams: 100, packing_type: "small", fragile: true)
    create_product(code: "SKU-HAZ", name: "危険物商品", category: "雑貨",
                   weight_grams: 100, packing_type: "small", hazardous: true)
    create_product(code: "SKU-CPN", name: "クーポン対象商品", category: "雑貨",
                   weight_grams: 100, packing_type: "small", coupon: true)

    get products_path, params: { fragile: "1" }
    expect(inertia_prop_values("products", "code")).to eq(%w[SKU-FRA])

    get products_path, params: { hazardous: "1" }
    expect(inertia_prop_values("products", "code")).to eq(%w[SKU-HAZ])

    get products_path, params: { coupon: "1" }
    expect(inertia_prop_values("products", "code")).to eq(%w[SKU-CPN])
  end

  it "create and update accept price and tax_rate, invalid values are rejected" do
    post products_path, params: { product: product_params(
      "SKU-230", "価格あり商品", variant: { price: 1000, tax_rate: 8 }
    ) }
    product = Product.find_by!(code: "SKU-230")
    variant = product.product_variants.first
    expect(variant.price).to eq(1000)
    expect(variant.tax_rate).to eq(8)

    # 販売金額は空欄で未設定に戻せる
    patch product_path(product), params: { product: {
      name: product.name,
      product_variants_attributes: [ existing_variant_params(product, variant: { price: "" }) ]
    } }
    expect(variant.reload.price).to be_nil

    patch product_path(product), params: { product: {
      name: product.name,
      product_variants_attributes: [ existing_variant_params(product, variant: { price: -1 }) ]
    } }
    expect(variant.reload.price).to be_nil

    patch product_path(product), params: { product: {
      name: product.name,
      product_variants_attributes: [ existing_variant_params(product, variant: { tax_rate: 5 }) ]
    } }
    expect(variant.reload.tax_rate).to eq(8)
  end

  it "index props include variant price and tax_rate" do
    product_variants(:one).update!(price: 1000, tax_rate: 8)

    get products_path, params: { code: "SKU-001" }

    variant = inertia_props.fetch("products").first.fetch("variants").first
    expect(variant.fetch("price")).to eq(1000)
    expect(variant.fetch("tax_rate")).to eq(8)
  end
end
