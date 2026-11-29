# frozen_string_literal: true

require "test_helper"

class StockSerializerTest < ActiveSupport::TestCase
  test "as_json computes available quantity from the stock columns" do
    stock = stocks(:a_001) # quantity 10
    stock.update!(allocated_quantity: 4)
    json = StockSerializer.new(stock).as_json
    assert_equal stock.id, json[:id]
    assert_equal "A001 第1倉庫", json[:location_label]
    assert_equal "001", json[:shelf_code]
    assert_equal "上段", json[:shelf_name]
    assert_equal 10, json[:quantity]
    assert_equal 4, json[:allocated_quantity]
    assert_equal 6, json[:available_quantity]
  end

  test "shelf_name falls back to empty string" do
    stock = stocks(:b_001)
    json = StockSerializer.new(stock).as_json
    assert_equal "", json[:shelf_name]
  end
end
