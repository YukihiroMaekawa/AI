# frozen_string_literal: true

require "test_helper"

class ShelfTest < ActiveSupport::TestCase
  test "qr_payload contains warehouse, location and shelf codes" do
    assert_equal "SHELF1:MAIN:A001:001", shelves(:a001_001).qr_payload
    assert_equal "SHELF1:MAIN:A002:001", shelves(:a002_001).qr_payload
  end

  test "code must be unique within a location but can repeat across locations" do
    duplicate = Shelf.new(location: locations(:a001), code: "001")
    assert_not duplicate.valid?
    assert duplicate.errors[:code].present?

    other_location = Location.create!(warehouse: warehouses(:sub), code: "B001", name: "サブロケ")
    shelf = Shelf.new(location: other_location, code: "001", name: "棚")
    assert shelf.valid?
  end
end
