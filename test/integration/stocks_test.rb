# frozen_string_literal: true

require "test_helper"

class StocksIntegrationTest < ActionDispatch::IntegrationTest
  test "index groups stocks by product with totals per location and shelf" do
    get stocks_path
    assert_response :success
    assert_match "商品A", response.body
    assert_match '"total_quantity":30', response.body
    assert_match '"shelf_code":"001"', response.body
  end

  test "same product can be stocked on multiple shelves" do
    product = products(:one)
    assert_equal 2, product.stocks.count
    assert_equal 30, product.stocks.sum(&:quantity)
  end

  test "duplicate product and shelf combination is rejected" do
    assert_no_difference "Stock.count" do
      post stocks_path, params: { stock: {
        product_id: products(:one).id, shelf_id: shelves(:a001_001).id, quantity: 3
      } }
    end
  end

  test "create stock on a new shelf and update quantity" do
    assert_difference "Stock.count", 1 do
      post stocks_path, params: { stock: {
        product_id: products(:two).id, shelf_id: shelves(:a001_001).id, quantity: 7
      } }
    end
    stock = Stock.find_by(product: products(:two), shelf: shelves(:a001_001))
    patch stock_path(stock), params: { stock: { quantity: 9 } }
    assert_equal 9, stock.reload.quantity
  end

  test "negative quantity is rejected and destroy removes the stock" do
    stock = stocks(:a_001)
    patch stock_path(stock), params: { stock: { quantity: -1 } }
    assert_equal 10, stock.reload.quantity
    assert_difference "Stock.count", -1 do
      delete stock_path(stock)
    end
  end

  test "product with stocks and shelf with stocks cannot be destroyed" do
    assert_no_difference "Product.count" do
      delete product_path(products(:one))
    end
    assert_no_difference "Shelf.count" do
      delete shelf_path(shelves(:a001_001))
    end
  end

  test "index paginates by warehouse and product group without splitting groups" do
    warehouse = Warehouse.create!(code: "PGWH", name: "ページング倉庫")
    location = Location.create!(warehouse: warehouse, code: "PGL", name: "ページングロケ")
    shelf = Shelf.create!(location: location, code: "001", name: "棚1")
    codes = (1..21).map { |i| format("PG-%02d", i) }
    codes.each { |code| create_stocked_product(code: code, quantity: 5, shelf: shelf) }

    get stocks_path
    total_groups = response.body[/"total_count":(\d+)/, 1].to_i
    assert_operator total_groups, :>=, 21

    seen = []
    page_sizes = []
    (1..(total_groups / 20.0).ceil).each do |page|
      get stocks_path, params: { page: page }
      assert_response :success
      page_sizes << response.body.scan(/"product":\{"id":/).size
      seen.concat(response.body.scan(/"product":\{"id":\d+,"code":"([^"]+)"/).flatten)
    end
    assert_equal 20, page_sizes.first
    assert_equal codes.sort, (seen & codes).sort
    assert_equal codes.size, seen.count { |code| codes.include?(code) }
  end

  test "index can be filtered by location" do
    get stocks_path, params: { location_id: locations(:a002).id }
    assert_response :success
    assert_match "商品B", response.body
    assert_no_match "商品A", response.body
  end
end
