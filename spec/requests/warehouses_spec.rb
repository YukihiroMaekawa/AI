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
