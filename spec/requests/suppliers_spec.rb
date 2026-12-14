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
    expect(inertia_prop_values("suppliers", "code")).to eq(%w[SUP-002])

    get suppliers_path, params: { name: "仕入先A" }
    expect(inertia_prop_values("suppliers", "code")).to eq(%w[SUP-001])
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

  it "create and update accept payment destinations (currency + address)" do
    post suppliers_path, params: { supplier: {
      code: "SUP-101", name: "支払い先仕入先",
      payment_destinations_attributes: [
        { currency: "USDT", address: "TMVQGm1qAQYVdetCeGRRkTWYYrLXuHK2HC" },
        { currency: "USDC", address: "FVen3X669xLzsi6N2V91DoiyzHzg1uAgqiT8jZ9nS96Z" },
        { currency: "USDT", address: "0x7E5F4552091A69125d5DfCb7b8C2659029395Bdf" }
      ]
    } }
    supplier = Supplier.find_by!(code: "SUP-101")
    expect(supplier.payment_destinations.ordered.map { |d| [ d.currency, d.network ] })
      .to eq([ %w[USDC solana], %w[USDT tron], %w[USDT ethereum] ])

    destination = supplier.payment_destinations.find_by!(network: "tron")
    patch supplier_path(supplier), params: { supplier: {
      payment_destinations_attributes: [ { id: destination.id, currency: "USDT",
                                           address: "invalid" } ]
    } }
    expect(destination.reload.address).to eq("TMVQGm1qAQYVdetCeGRRkTWYYrLXuHK2HC")
  end

  it "payment destination address changes are recorded in the audit log" do
    supplier = suppliers(:sup_one)
    destination = supplier.payment_destinations.create!(
      currency: "USDT", address: "TMVQGm1qAQYVdetCeGRRkTWYYrLXuHK2HC"
    )

    expect {
      patch supplier_path(supplier), params: { supplier: {
        payment_destinations_attributes: [
          { id: destination.id, currency: "USDT",
            address: "TXYZopYRdj2D9XRtbG411XZZ3kM5VkAeBf" }
        ]
      } }
    }.to change {
      AuditLog.where(subject_type: "SupplierPaymentDestination", action: "updated").count
    }.by(1)
    audit = AuditLog.where(subject_type: "SupplierPaymentDestination").last
    expect(audit.field_changes["address"])
      .to eq([ "TMVQGm1qAQYVdetCeGRRkTWYYrLXuHK2HC",
               "TXYZopYRdj2D9XRtbG411XZZ3kM5VkAeBf" ])
  end

  it "payment_test redirects with notice and records an audit log on success" do
    supplier = suppliers(:sup_one)
    destination = supplier.payment_destinations.create!(
      currency: "USDT", address: "TMVQGm1qAQYVdetCeGRRkTWYYrLXuHK2HC"
    )
    result = Payments::PaymentTest::Result.new(
      success: true, tx_id: "ab" * 32, message: "送金しました"
    )
    allow(Payments::PaymentTest).to receive(:call).and_return(result)
    allow(ApiRateLimiter).to receive(:check)
      .and_return(ApiRateLimiter::Result.new(allowed: true))

    expect {
      post payment_test_supplier_payment_destination_path(supplier, destination)
    }.to change { AuditLog.where(action: "payment_test", result: "success").count }.by(1)
    expect(response).to redirect_to(suppliers_path)
    expect(flash[:notice]).to include("ab" * 32)
    expect(Payments::PaymentTest).to have_received(:call)
      .with(currency: "USDT", address: "TMVQGm1qAQYVdetCeGRRkTWYYrLXuHK2HC")
    audit = AuditLog.where(action: "payment_test").last
    expect(audit.details["tx_id"]).to eq("ab" * 32)
    expect(audit.details["currency"]).to eq("USDT")
    expect(audit.details.to_s).not_to include("TMVQGm1qAQYVdetCeGRRkTWYYrLXuHK2HC")
  end

  it "payment_test redirects with alert and records a failure audit log" do
    supplier = suppliers(:sup_one)
    destination = supplier.payment_destinations.create!(
      currency: "USDC", address: "FVen3X669xLzsi6N2V91DoiyzHzg1uAgqiT8jZ9nS96Z"
    )
    result = Payments::PaymentTest::Result.new(
      success: false, tx_id: nil, message: "残高不足です"
    )
    allow(Payments::PaymentTest).to receive(:call).and_return(result)
    allow(ApiRateLimiter).to receive(:check)
      .and_return(ApiRateLimiter::Result.new(allowed: true))

    expect {
      post payment_test_supplier_payment_destination_path(supplier, destination)
    }.to change { AuditLog.where(action: "payment_test", result: "failure").count }.by(1)
    expect(response).to redirect_to(suppliers_path)
    expect(flash[:alert]).to include("残高不足です")
  end

  it "payment_test is rate limited" do
    supplier = suppliers(:sup_one)
    destination = supplier.payment_destinations.create!(
      currency: "USDT", address: "TMVQGm1qAQYVdetCeGRRkTWYYrLXuHK2HC"
    )
    allow(Payments::PaymentTest).to receive(:call)
    allow(ApiRateLimiter).to receive(:check)
      .and_return(ApiRateLimiter::Result.new(allowed: false, retry_after: 30))

    post payment_test_supplier_payment_destination_path(supplier, destination)
    expect(response).to redirect_to(suppliers_path)
    expect(flash[:alert]).to include("多すぎます")
    expect(Payments::PaymentTest).not_to have_received(:call)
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
