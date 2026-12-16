# frozen_string_literal: true

require "rails_helper"

# 商品はコード・名称・商品企画だけを持ち、販売用商品CD・SKU・販売金額は
# 商品特性、カテゴリ・重量・梱包・在庫下限などは商品戸籍が持つ。
RSpec.describe Product do
  def build_product(**attrs)
    product = Product.new({ code: "0001", name: "洋服" }.merge(attrs))
    variant = product.product_variants.build(sales_code: "0001-1", sku: "1111",
                                            color: "白", size: "100", price: 1000)
    variant.build_product_registry(category: "衣料", weight_grams: 300, packing_type: "small")
    product
  end

  it "valid product with a variant and registry can be saved" do
    expect(build_product.valid?).to be_truthy
  end

  it "code must be unique" do
    build_product.save!
    duplicate = build_product(name: "別商品")
    expect(duplicate.valid?).to be_falsey
    expect(duplicate.errors[:code]).to be_present
  end

  it "name is required and at least one variant is required" do
    expect(build_product(name: "").valid?).to be_falsey

    product = Product.new(code: "0002", name: "特性なし")
    expect(product.valid?).to be_falsey
    expect(product.errors[:base].join).to include("商品特性を1件以上")
  end

  it "sales_code and sku must be unique" do
    build_product.save!
    duplicate = Product.new(code: "0002", name: "別商品")
    variant = duplicate.product_variants.build(sales_code: "0001-1", sku: "1111")
    variant.build_product_registry(category: "衣料", weight_grams: 100, packing_type: "small")

    expect(duplicate.valid?).to be_falsey
    expect(variant.errors[:sales_code]).to be_present
    expect(variant.errors[:sku]).to be_present
  end

  it "same color and size cannot be duplicated within a product" do
    product = build_product
    variant = product.product_variants.build(sales_code: "0001-2", sku: "2222",
                                            color: "白", size: "100")
    variant.build_product_registry(category: "衣料", weight_grams: 300, packing_type: "small")

    expect(product.valid?).to be_falsey
    expect(variant.errors[:base].join).to include("同じ色・サイズ")
  end

  it "registry weight_grams must be a positive integer" do
    [ 0, -1, 1.5 ].each do |value|
      product = build_product
      product.product_variants.first.product_registry.weight_grams = value
      expect(product.valid?).to be_falsey, value.to_s
    end
  end

  it "registry packing_type must be one of the defined values" do
    product = build_product
    product.product_variants.first.product_registry.packing_type = "unknown"
    expect(product.valid?).to be_falsey

    ProductRegistry::PACKING_TYPES.each_key do |value|
      product = build_product
      product.product_variants.first.product_registry.packing_type = value
      expect(product.valid?).to be_truthy, value
    end
  end

  it "registry category is required" do
    product = build_product
    product.product_variants.first.product_registry.category = ""
    expect(product.valid?).to be_falsey
  end

  it "registry low_stock_threshold is optional and must be a non-negative integer" do
    [ nil, 0, 10 ].each do |value|
      product = build_product
      product.product_variants.first.product_registry.low_stock_threshold = value
      expect(product.valid?).to be_truthy, value.inspect
    end
    [ -1, 1.5 ].each do |value|
      product = build_product
      product.product_variants.first.product_registry.low_stock_threshold = value
      expect(product.valid?).to be_falsey, value.to_s
    end
  end
end
