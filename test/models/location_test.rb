# frozen_string_literal: true

require "test_helper"

class LocationTest < ActiveSupport::TestCase
  test "code must be unique within a warehouse but can repeat across warehouses" do
    duplicate = Location.new(warehouse: warehouses(:main), code: "A001", name: "重複ロケ")
    assert_not duplicate.valid?
    assert duplicate.errors[:code].present?

    other = Location.new(warehouse: warehouses(:sub), code: "A001", name: "サブ側ロケ")
    assert other.valid?
  end
end
