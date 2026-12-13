# frozen_string_literal: true

require "rails_helper"

RSpec.describe "Customers CRUD" do
  it "index lists customers with point balances" do
    get customers_path
    expect(response).to have_http_status(:success)
    expect(response.body).to include("CUS-001")
    expect(response.body).to include("顧客A")
    expect(inertia_prop_values("customers", "point_balance")).to eq([ 91, 50 ])
  end

  it "index filters by code and name" do
    get customers_path, params: { code: "002" }
    expect(inertia_prop_values("customers", "code")).to eq(%w[CUS-002])

    get customers_path, params: { name: "顧客A" }
    expect(inertia_prop_values("customers", "code")).to eq(%w[CUS-001])
  end

  it "show renders the customer with point transaction history" do
    get customer_path(customers(:cus_one))
    expect(response).to have_http_status(:success)
    expect(inertia_component).to eq("customers/show")
    customer = inertia_props.fetch("customer")
    expect(customer["point_balance"]).to eq(91)
    expect(customer["point_transactions"].map { |tx| tx["kind_label"] }).to eq(%w[付与 利用])
    expect(customer["point_transactions"].map { |tx| tx["order_number"] })
      .to eq(%w[ORD-2026-002 ORD-2026-001])
  end

  it "create customer with valid params and zero balance" do
    expect {
      post customers_path, params: { customer: {
        code: "CUS-100", name: "新規顧客", address: "東京都新宿区1-1",
        phone: "090-0000-9999", email: "new@example.com", point_balance: 999
      } }
    }.to change { Customer.count }.by(1)
    expect(response).to redirect_to(customers_path)
    # 残高はフォームから直接設定できない
    expect(Customer.find_by!(code: "CUS-100").point_balance).to eq(0)
  end

  it "create with duplicate code is rejected" do
    expect {
      post customers_path, params: { customer: { code: "CUS-001", name: "重複" } }
    }.not_to change { Customer.count }
  end

  it "update changes fields but not code or point balance" do
    customer = customers(:cus_one)
    patch customer_path(customer), params: { customer: {
      code: "CHANGED", name: "変更顧客", address: "変更住所",
      phone: "03-0000-0000", email: "changed@example.com", point_balance: 0
    } }
    expect(response).to redirect_to(customers_path)
    customer.reload
    expect(customer.code).to eq("CUS-001")
    expect(customer.name).to eq("変更顧客")
    expect(customer.point_balance).to eq(91)
  end

  it "destroy removes an unused customer" do
    customer = Customer.create!(code: "CUS-999", name: "未使用顧客")
    expect {
      delete customer_path(customer)
    }.to change { Customer.count }.by(-1)
    expect(response).to redirect_to(customers_path)
  end

  it "destroy is blocked while orders reference the customer" do
    expect {
      delete customer_path(customers(:cus_one))
    }.not_to change { Customer.count }
    expect(response).to redirect_to(customers_path)
  end

  it "audit log excludes personal fields from customer changes" do
    post customers_path, params: { customer: {
      code: "CUS-500", name: "監査顧客", address: "秘密の住所",
      phone: "090-1111-2222", email: "secret@example.com"
    } }
    log = AuditLog.where(feature: "customers", subject_type: "Customer").last
    expect(log).to be_present
    changes = log.field_changes.to_s
    expect(changes).not_to include("監査顧客")
    expect(changes).not_to include("秘密の住所")
    expect(changes).not_to include("090-1111-2222")
    expect(changes).not_to include("secret@example.com")
    expect(log.field_changes.keys).to include("code", "point_balance")
  end
end
