# frozen_string_literal: true

require "test_helper"

class WarehousesControllerTest < ActionDispatch::IntegrationTest
  test "creates a warehouse" do
    assert_difference "Warehouse.count", 1 do
      post warehouses_path, params: { warehouse: { code: "EAST", name: "東日本倉庫" } }
    end
    assert_redirected_to warehouses_path
    assert_equal "東日本倉庫", Warehouse.find_by(code: "EAST").name
  end

  test "cannot delete a warehouse that has locations" do
    assert_no_difference "Warehouse.count" do
      delete warehouse_path(warehouses(:main))
    end
    assert_redirected_to warehouses_path
  end

  test "deletes a warehouse without locations" do
    assert_difference "Warehouse.count", -1 do
      delete warehouse_path(warehouses(:sub))
    end
    assert_redirected_to warehouses_path
  end
end
