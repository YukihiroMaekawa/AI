# frozen_string_literal: true

require "test_helper"

class ProductTest < ActiveSupport::TestCase
  def valid_attributes
    { code: "SKU-100", name: "テスト商品", category: "食品", weight_grams: 300, packing_type: "small" }
  end

  test "valid product can be saved" do
    assert Product.new(valid_attributes).valid?
  end

  test "code must be unique" do
    Product.create!(valid_attributes)
    duplicate = Product.new(valid_attributes.merge(name: "別商品"))
    assert_not duplicate.valid?
    assert duplicate.errors[:code].present?
  end

  test "weight_grams must be a positive integer" do
    assert_not Product.new(valid_attributes.merge(weight_grams: 0)).valid?
    assert_not Product.new(valid_attributes.merge(weight_grams: -1)).valid?
    assert_not Product.new(valid_attributes.merge(weight_grams: 1.5)).valid?
  end

  test "packing_type must be one of the defined values" do
    assert_not Product.new(valid_attributes.merge(packing_type: "unknown")).valid?
    Product::PACKING_TYPES.each_key do |value|
      assert Product.new(valid_attributes.merge(packing_type: value)).valid?, value
    end
  end

  test "name and category are required" do
    assert_not Product.new(valid_attributes.merge(name: "")).valid?
    assert_not Product.new(valid_attributes.merge(category: "")).valid?
  end
end
