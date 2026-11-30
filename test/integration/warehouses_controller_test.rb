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

  test "create with a duplicate code does not save" do
    assert_no_difference "Warehouse.count" do
      post warehouses_path, params: { warehouse: { code: "MAIN", name: "重複倉庫" } }
    end
    assert_redirected_to new_warehouse_path
  end

  test "update changes the name but not the code" do
    warehouse = warehouses(:sub)
    patch warehouse_path(warehouse), params: { warehouse: { code: "CHANGED", name: "変更サブ倉庫" } }
    assert_redirected_to warehouses_path
    warehouse.reload
    assert_equal "SUB", warehouse.code
    assert_equal "変更サブ倉庫", warehouse.name
  end

  test "update with a blank name does not save" do
    warehouse = warehouses(:sub)
    patch warehouse_path(warehouse), params: { warehouse: { name: "" } }
    assert_redirected_to edit_warehouse_path(warehouse)
    assert_equal "サブ倉庫", warehouse.reload.name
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
