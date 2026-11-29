# frozen_string_literal: true

require "test_helper"

class LocationsShelvesIntegrationTest < ActionDispatch::IntegrationTest
  test "locations index lists locations with shelves count" do
    get locations_path
    assert_response :success
    assert_match "A001", response.body
    assert_match "第1倉庫", response.body
  end

  test "create location and duplicate code is rejected" do
    assert_difference "Location.count", 1 do
      post locations_path, params: { location: { code: "B001", name: "第3倉庫", warehouse_id: warehouses(:main).id } }
    end
    assert_no_difference "Location.count" do
      post locations_path, params: { location: { code: "B001", name: "重複", warehouse_id: warehouses(:main).id } }
    end
  end

  test "location with shelves cannot be destroyed" do
    assert_no_difference "Location.count" do
      delete location_path(locations(:a001))
    end
    empty = Location.create!(code: "Z999", name: "空の倉庫", warehouse: warehouses(:main))
    assert_difference "Location.count", -1 do
      delete location_path(empty)
    end
  end

  test "shelves index can be filtered by location" do
    get shelves_path, params: { location_id: locations(:a002).id }
    assert_response :success
    assert_no_match "上段", response.body
  end

  test "shelf QR labels page lists shelves with their QR payloads" do
    get shelf_qr_labels_path
    assert_response :success
    assert_match "SHELF1:MAIN:A001:001", response.body
    assert_match "SHELF1:MAIN:A002:001", response.body
  end

  test "shelf code must be unique within a location but can repeat across locations" do
    assert_no_difference "Shelf.count" do
      post shelves_path, params: { shelf: { location_id: locations(:a001).id, code: "001", name: "重複" } }
    end
    assert_difference "Shelf.count", 1 do
      post shelves_path, params: { shelf: { location_id: locations(:a002).id, code: "002", name: "別ロケ" } }
    end
  end

  test "shelf update does not change code or location" do
    shelf = shelves(:a001_001)
    patch shelf_path(shelf), params: { shelf: { location_id: locations(:a002).id, code: "999", name: "変更名" } }
    shelf.reload
    assert_equal "001", shelf.code
    assert_equal locations(:a001).id, shelf.location_id
    assert_equal "変更名", shelf.name
  end
end
