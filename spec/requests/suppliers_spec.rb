# frozen_string_literal: true

require "rails_helper"

RSpec.describe "Suppliers CRUD" do
  it "index lists suppliers" do
    get suppliers_path
    expect(response).to have_http_status(:success)
    expect(response.body).to include("SUP-001")
    expect(response.body).to include("仕入先A")
    expect(response.body).to include("SUP-002")
  end

  it "index filters by code and name" do
    get suppliers_path, params: { code: "002" }
    expect(response.body).to include("SUP-002")
    expect(response.body).not_to include("SUP-001")

    get suppliers_path, params: { name: "仕入先A" }
    expect(response.body).to include("SUP-001")
    expect(response.body).not_to include("SUP-002")
  end

  it "create supplier with valid params" do
    expect {
      post suppliers_path, params: { supplier: {
        code: "SUP-100", name: "新規仕入先", address: "東京都新宿区1-1"
      } }
    }.to change { Supplier.count }.by(1)
    expect(response).to redirect_to(suppliers_path)
  end

  it "create with duplicate code is rejected" do
    expect {
      post suppliers_path, params: { supplier: { code: "SUP-001", name: "重複" } }
    }.not_to change { Supplier.count }
  end

  it "update changes fields but not code" do
    supplier = suppliers(:sup_one)
    patch supplier_path(supplier), params: { supplier: {
      code: "CHANGED", name: "変更仕入先", address: "変更住所"
    } }
    expect(response).to redirect_to(suppliers_path)
    supplier.reload
    expect(supplier.code).to eq("SUP-001")
    expect(supplier.name).to eq("変更仕入先")
    expect(supplier.address).to eq("変更住所")
  end

  it "destroy removes the supplier" do
    supplier = Supplier.create!(code: "SUP-999", name: "未使用仕入先")
    expect {
      delete supplier_path(supplier)
    }.to change { Supplier.count }.by(-1)
    expect(response).to redirect_to(suppliers_path)
  end

  it "destroy is blocked while inbound schedules reference the supplier" do
    expect {
      delete supplier_path(suppliers(:sup_one))
    }.not_to change { Supplier.count }
    expect(response).to redirect_to(suppliers_path)
  end
end
