# frozen_string_literal: true

require "test_helper"

class WarehouseTest < ActiveSupport::TestCase
  test "code must be unique across all warehouses" do
    duplicate = Warehouse.new(code: "MAIN", name: "重複倉庫")

    assert_not duplicate.valid?
    assert duplicate.errors[:code].present?
  end

  test "code and name are required" do
    warehouse = Warehouse.new(code: nil, name: nil)

    assert_not warehouse.valid?
    assert warehouse.errors[:code].present?
    assert warehouse.errors[:name].present?
  end
end
