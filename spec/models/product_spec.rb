# frozen_string_literal: true

require "rails_helper"

RSpec.describe Product do
  def valid_attributes
    { code: "SKU-100", name: "テスト商品", category: "食品", weight_grams: 300, packing_type: "small" }
  end

  it "valid product can be saved" do
    expect(Product.new(valid_attributes).valid?).to be_truthy
  end

  it "code must be unique" do
    Product.create!(valid_attributes)
    duplicate = Product.new(valid_attributes.merge(name: "別商品"))
    expect(duplicate.valid?).to be_falsey
    expect(duplicate.errors[:code]).to be_present
  end

  it "weight_grams must be a positive integer" do
    expect(Product.new(valid_attributes.merge(weight_grams: 0)).valid?).to be_falsey
    expect(Product.new(valid_attributes.merge(weight_grams: -1)).valid?).to be_falsey
    expect(Product.new(valid_attributes.merge(weight_grams: 1.5)).valid?).to be_falsey
  end

  it "packing_type must be one of the defined values" do
    expect(Product.new(valid_attributes.merge(packing_type: "unknown")).valid?).to be_falsey
    Product::PACKING_TYPES.each_key do |value|
      expect(Product.new(valid_attributes.merge(packing_type: value)).valid?).to be_truthy, value
    end
  end

  it "name and category are required" do
    expect(Product.new(valid_attributes.merge(name: "")).valid?).to be_falsey
    expect(Product.new(valid_attributes.merge(category: "")).valid?).to be_falsey
  end

  it "low_stock_threshold is optional and must be a non-negative integer" do
    expect(Product.new(valid_attributes).valid?).to be_truthy
    expect(Product.new(valid_attributes.merge(low_stock_threshold: nil)).valid?).to be_truthy
    expect(Product.new(valid_attributes.merge(low_stock_threshold: 0)).valid?).to be_truthy
    expect(Product.new(valid_attributes.merge(low_stock_threshold: 10)).valid?).to be_truthy
    expect(Product.new(valid_attributes.merge(low_stock_threshold: -1)).valid?).to be_falsey
    expect(Product.new(valid_attributes.merge(low_stock_threshold: 1.5)).valid?).to be_falsey
  end
end
