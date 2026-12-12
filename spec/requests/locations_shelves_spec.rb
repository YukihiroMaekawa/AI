# frozen_string_literal: true

require "rails_helper"

RSpec.describe "Locations and shelves" do
  it "locations index lists locations with shelves count" do
    get locations_path
    expect(response).to have_http_status(:success)
    expect(response.body).to include("A001")
    expect(response.body).to include("第1倉庫")
  end

  it "create location and duplicate code is rejected" do
    expect {
      post locations_path, params: { location: { code: "B001", name: "第3倉庫", warehouse_id: warehouses(:main).id } }
    }.to change { Location.count }.by(1)
    expect {
      post locations_path, params: { location: { code: "B001", name: "重複", warehouse_id: warehouses(:main).id } }
    }.not_to change { Location.count }
  end

  it "location with shelves cannot be destroyed" do
    expect {
      delete location_path(locations(:a001))
    }.not_to change { Location.count }
    empty = Location.create!(code: "Z999", name: "空の倉庫", warehouse: warehouses(:main))
    expect {
      delete location_path(empty)
    }.to change { Location.count }.by(-1)
  end

  it "shelves index can be filtered by location" do
    get shelves_path, params: { location_id: locations(:a002).id }
    expect(response).to have_http_status(:success)
    expect(response.body).not_to include("上段")
  end

  it "shelf QR labels page lists shelves with their QR payloads" do
    get shelf_qr_labels_path
    expect(response).to have_http_status(:success)
    expect(response.body).to include("SHELF1:MAIN:A001:001")
    expect(response.body).to include("SHELF1:MAIN:A002:001")
  end

  it "shelf code must be unique within a location but can repeat across locations" do
    expect {
      post shelves_path, params: { shelf: { location_id: locations(:a001).id, code: "001", name: "重複" } }
    }.not_to change { Shelf.count }
    expect {
      post shelves_path, params: { shelf: { location_id: locations(:a002).id, code: "002", name: "別ロケ" } }
    }.to change { Shelf.count }.by(1)
  end

  it "location update changes the name but not the code" do
    location = locations(:a002)
    patch location_path(location), params: { location: { code: "ZZZ", name: "変更ロケ", priority: 3 } }
    expect(response).to redirect_to(locations_path)
    location.reload
    expect(location.code).to eq("A002")
    expect(location.name).to eq("変更ロケ")
    expect(location.priority).to eq(3)
  end

  it "location update with a blank name does not save" do
    location = locations(:a002)
    patch location_path(location), params: { location: { name: "" } }
    expect(response).to redirect_to(edit_location_path(location))
    expect(location.reload.name).to eq("第2倉庫")
  end

  it "shelf without stocks can be destroyed" do
    shelf = Shelf.create!(location: locations(:a001), code: "900", name: "空き棚")
    expect {
      delete shelf_path(shelf)
    }.to change { Shelf.count }.by(-1)
    expect(response).to redirect_to(shelves_path)
  end

  it "shelf update does not change code or location" do
    shelf = shelves(:a001_001)
    patch shelf_path(shelf), params: { shelf: { location_id: locations(:a002).id, code: "999", name: "変更名" } }
    shelf.reload
    expect(shelf.code).to eq("001")
    expect(shelf.location_id).to eq(locations(:a001).id)
    expect(shelf.name).to eq("変更名")
  end
end
