# frozen_string_literal: true

require "rails_helper"

RSpec.describe "Products" do
  it "index lists products" do
    get products_path
    expect(response).to have_http_status(:success)
    expect(response.body).to include("SKU-001")
    expect(response.body).to include("商品A")
  end

  it "index can be filtered by code, name and category" do
    get products_path, params: { code: "SKU-001" }
    expect(response).to have_http_status(:success)
    expect(response.body).to include("SKU-001")
    expect(response.body).not_to include("SKU-002")

    get products_path, params: { category: "日用品" }
    expect(response.body).to include("SKU-002")
    expect(response.body).not_to include("SKU-001")
  end

  it "create with valid params" do
    expect {
      post products_path, params: { product: {
        code: "SKU-200", name: "新商品", category: "食品", weight_grams: 100, packing_type: "large"
      } }
    }.to change { Product.count }.by(1)
    expect(response).to redirect_to(products_path)
  end

  it "create and update accept low_stock_threshold, negative is rejected" do
    post products_path, params: { product: {
      code: "SKU-210", name: "下限あり商品", category: "食品", weight_grams: 100,
      packing_type: "small", low_stock_threshold: 8
    } }
    product = Product.find_by(code: "SKU-210")
    expect(product.low_stock_threshold).to eq(8)

    patch product_path(product), params: { product: { low_stock_threshold: "" } }
    expect(product.reload.low_stock_threshold).to be_nil

    patch product_path(product), params: { product: { low_stock_threshold: -1 } }
    expect(product.reload.low_stock_threshold).to be_nil
  end

  it "create with duplicate code does not save" do
    expect {
      post products_path, params: { product: {
        code: "SKU-001", name: "重複", category: "食品", weight_grams: 100, packing_type: "large"
      } }
    }.not_to change { Product.count }
  end

  it "update changes attributes but not code" do
    product = products(:one)
    patch product_path(product), params: { product: {
      code: "CHANGED", name: "変更後", category: "日用品", weight_grams: 900, packing_type: "fragile"
    } }
    expect(response).to redirect_to(products_path)
    product.reload
    expect(product.code).to eq("SKU-001")
    expect(product.name).to eq("変更後")
    expect(product.weight_grams).to eq(900)
  end

  it "update with invalid params does not save" do
    product = products(:one)
    patch product_path(product), params: { product: {
      name: "変更後", category: "日用品", weight_grams: 0, packing_type: "fragile"
    } }
    expect(response).to redirect_to(edit_product_path(product))
    product.reload
    expect(product.name).to eq("商品A")
    expect(product.weight_grams).to eq(500)
  end

  it "destroy removes the product" do
    product = Product.create!(code: "SKU-DEL", name: "削除用", category: "食品", weight_grams: 10, packing_type: "small")
    expect {
      delete product_path(product)
    }.to change { Product.count }.by(-1)
    expect(response).to redirect_to(products_path)
  end
  it "create and update accept fragile and hazardous flags" do
    post products_path, params: { product: {
      code: "SKU-220", name: "取扱あり商品", category: "食品", weight_grams: 100,
      packing_type: "small", fragile: true, hazardous: true
    } }
    product = Product.find_by(code: "SKU-220")
    expect(product.fragile).to be_truthy
    expect(product.hazardous).to be_truthy

    patch product_path(product), params: { product: { fragile: false, hazardous: false } }
    expect(product.reload.fragile).to be_falsey
    expect(product.hazardous).to be_falsey
  end

  it "index can be filtered by fragile and hazardous flags" do
    Product.create!(code: "SKU-FRA", name: "割れ物商品", category: "雑貨",
                    weight_grams: 100, packing_type: "small", fragile: true)
    Product.create!(code: "SKU-HAZ", name: "危険物商品", category: "雑貨",
                    weight_grams: 100, packing_type: "small", hazardous: true)

    get products_path, params: { fragile: "1" }
    expect(inertia_prop_values("products", "code")).to eq(%w[SKU-FRA])

    get products_path, params: { hazardous: "1" }
    expect(inertia_prop_values("products", "code")).to eq(%w[SKU-HAZ])
  end

  it "create and update accept price and tax_rate, invalid values are rejected" do
    post products_path, params: { product: {
      code: "SKU-230", name: "価格あり商品", category: "食品", weight_grams: 100,
      packing_type: "small", price: 1000, tax_rate: 8
    } }
    product = Product.find_by(code: "SKU-230")
    expect(product.price).to eq(1000)
    expect(product.tax_rate).to eq(8)

    # 価格は空欄で未設定に戻せる
    patch product_path(product), params: { product: { price: "" } }
    expect(product.reload.price).to be_nil

    patch product_path(product), params: { product: { price: -1 } }
    expect(product.reload.price).to be_nil

    patch product_path(product), params: { product: { tax_rate: 5 } }
    expect(product.reload.tax_rate).to eq(8)
  end

  it "index props include price and tax_rate" do
    products(:one).update!(price: 1000, tax_rate: 8)

    get products_path, params: { code: "SKU-001" }

    expect(inertia_prop_values("products", "price")).to eq([ 1000 ])
    expect(inertia_prop_values("products", "tax_rate")).to eq([ 8 ])
  end
end
