# frozen_string_literal: true

require "test_helper"

class ProductsIntegrationTest < ActionDispatch::IntegrationTest
  test "index lists products" do
    get products_path
    assert_response :success
    assert_match "SKU-001", response.body
    assert_match "商品A", response.body
  end

  test "index can be filtered by code, name and category" do
    get products_path, params: { code: "SKU-001" }
    assert_response :success
    assert_match "SKU-001", response.body
    assert_no_match "SKU-002", response.body

    get products_path, params: { category: "日用品" }
    assert_match "SKU-002", response.body
    assert_no_match "SKU-001", response.body
  end

  test "create with valid params" do
    assert_difference "Product.count", 1 do
      post products_path, params: { product: {
        code: "SKU-200", name: "新商品", category: "食品", weight_grams: 100, packing_type: "large"
      } }
    end
    assert_redirected_to products_path
  end

  test "create with duplicate code does not save" do
    assert_no_difference "Product.count" do
      post products_path, params: { product: {
        code: "SKU-001", name: "重複", category: "食品", weight_grams: 100, packing_type: "large"
      } }
    end
  end

  test "update changes attributes but not code" do
    product = products(:one)
    patch product_path(product), params: { product: {
      code: "CHANGED", name: "変更後", category: "日用品", weight_grams: 900, packing_type: "fragile"
    } }
    assert_redirected_to products_path
    product.reload
    assert_equal "SKU-001", product.code
    assert_equal "変更後", product.name
    assert_equal 900, product.weight_grams
  end

  test "update with invalid params does not save" do
    product = products(:one)
    patch product_path(product), params: { product: {
      name: "変更後", category: "日用品", weight_grams: 0, packing_type: "fragile"
    } }
    assert_redirected_to edit_product_path(product)
    product.reload
    assert_equal "商品A", product.name
    assert_equal 500, product.weight_grams
  end

  test "destroy removes the product" do
    product = Product.create!(code: "SKU-DEL", name: "削除用", category: "食品", weight_grams: 10, packing_type: "small")
    assert_difference "Product.count", -1 do
      delete product_path(product)
    end
    assert_redirected_to products_path
  end
end
