# frozen_string_literal: true

require "rails_helper"

RSpec.describe "Warehouses" do
  it "creates a warehouse" do
    expect {
      post warehouses_path, params: { warehouse: { code: "EAST", name: "東日本倉庫" } }
    }.to change { Warehouse.count }.by(1)
    expect(response).to redirect_to(warehouses_path)
    expect(Warehouse.find_by(code: "EAST").name).to eq("東日本倉庫")
  end

  it "create with a duplicate code does not save" do
    expect {
      post warehouses_path, params: { warehouse: { code: "MAIN", name: "重複倉庫" } }
    }.not_to change { Warehouse.count }
    expect(response).to redirect_to(new_warehouse_path)
  end

  it "update changes the name but not the code" do
    warehouse = warehouses(:sub)
    patch warehouse_path(warehouse), params: { warehouse: { code: "CHANGED", name: "変更サブ倉庫" } }
    expect(response).to redirect_to(warehouses_path)
    warehouse.reload
    expect(warehouse.code).to eq("SUB")
    expect(warehouse.name).to eq("変更サブ倉庫")
  end

  it "update with a blank name does not save" do
    warehouse = warehouses(:sub)
    patch warehouse_path(warehouse), params: { warehouse: { name: "" } }
    expect(response).to redirect_to(edit_warehouse_path(warehouse))
    expect(warehouse.reload.name).to eq("サブ倉庫")
  end

  it "assigns and updates delivery areas" do
    area = Area.create!(
      name: "東京東部",
      area_components_attributes: [ { prefecture: "東京都", municipality: "足立区" } ]
    )
    warehouse = warehouses(:sub)

    patch warehouse_path(warehouse), as: :json, params: {
      id: warehouse.id, code: warehouse.code, name: warehouse.name, area_ids: [ area.id.to_s ]
    }

    expect(response).to redirect_to(warehouses_path)
    expect(warehouse.reload.areas).to contain_exactly(area)
  end

  it "creates a warehouse with selected delivery areas" do
    area = Area.create!(
      name: "埼玉県",
      area_components_attributes: [ { prefecture: "埼玉県" } ]
    )

    expect {
      post warehouses_path, as: :json, params: {
        code: "WEST", name: "西日本倉庫", area_ids: [ area.id.to_s ]
      }
    }.to change(Warehouse, :count).by(1)

    expect(Warehouse.find_by!(code: "WEST").areas).to contain_exactly(area)
  end

  it "provides delivery areas to warehouse forms" do
    area = Area.create!(
      name: "埼玉県",
      area_components_attributes: [ { prefecture: "埼玉県" } ]
    )

    get new_warehouse_path

    expect(inertia_props.fetch("areas")).to include(
      a_hash_including("id" => area.id, "label" => "埼玉県")
    )
  end

  it "cannot delete a warehouse that has locations" do
    expect {
      delete warehouse_path(warehouses(:main))
    }.not_to change { Warehouse.count }
    expect(response).to redirect_to(warehouses_path)
  end

  it "deletes a warehouse without locations" do
    expect {
      delete warehouse_path(warehouses(:sub))
    }.to change { Warehouse.count }.by(-1)
    expect(response).to redirect_to(warehouses_path)
  end
end
