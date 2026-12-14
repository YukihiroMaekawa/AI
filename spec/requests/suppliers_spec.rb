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

  it "create and update accept usdt_payment_address" do
    post suppliers_path, params: { supplier: {
      code: "SUP-101", name: "USDT仕入先",
      usdt_payment_address: "TMVQGm1qAQYVdetCeGRRkTWYYrLXuHK2HC"
    } }
    supplier = Supplier.find_by!(code: "SUP-101")
    expect(supplier.usdt_payment_address).to eq("TMVQGm1qAQYVdetCeGRRkTWYYrLXuHK2HC")

    patch supplier_path(supplier), params: { supplier: { usdt_payment_address: "invalid" } }
    expect(supplier.reload.usdt_payment_address).to eq("TMVQGm1qAQYVdetCeGRRkTWYYrLXuHK2HC")
  end

  it "payment_test redirects with notice and records an audit log on success" do
    supplier = suppliers(:sup_one)
    result = Payments::UsdtPaymentTest::Result.new(
      success: true, tx_hash: "ab" * 32, message: "送金しました"
    )
    allow(Payments::UsdtPaymentTest).to receive(:call).and_return(result)

    expect {
      post payment_test_supplier_path(supplier)
    }.to change { AuditLog.where(action: "payment_test", result: "success").count }.by(1)
    expect(response).to redirect_to(suppliers_path)
    expect(flash[:notice]).to include("ab" * 32)
    audit = AuditLog.where(action: "payment_test").last
    expect(audit.details["tx_hash"]).to eq("ab" * 32)
    expect(audit.details.to_s).not_to include("TMVQGm1qAQYVdetCeGRRkTWYYrLXuHK2HC")
  end

  it "payment_test redirects with alert and records a failure audit log" do
    supplier = suppliers(:sup_one)
    result = Payments::UsdtPaymentTest::Result.new(
      success: false, tx_hash: nil, message: "残高不足です"
    )
    allow(Payments::UsdtPaymentTest).to receive(:call).and_return(result)

    expect {
      post payment_test_supplier_path(supplier)
    }.to change { AuditLog.where(action: "payment_test", result: "failure").count }.by(1)
    expect(response).to redirect_to(suppliers_path)
    expect(flash[:alert]).to include("残高不足です")
  end

  it "create and update accept ethereum_payment_address" do
    post suppliers_path, params: { supplier: {
      code: "SUP-102", name: "Ethereum仕入先",
      ethereum_payment_address: "0x7E5F4552091A69125d5DfCb7b8C2659029395Bdf"
    } }
    supplier = Supplier.find_by!(code: "SUP-102")
    expect(supplier.ethereum_payment_address).to eq("0x7E5F4552091A69125d5DfCb7b8C2659029395Bdf")

    patch supplier_path(supplier), params: { supplier: { ethereum_payment_address: "invalid" } }
    expect(supplier.reload.ethereum_payment_address)
      .to eq("0x7E5F4552091A69125d5DfCb7b8C2659029395Bdf")
  end

  it "ethereum_usdc_payment_test redirects with notice and records an audit log" do
    supplier = suppliers(:sup_one)
    result = Payments::EthereumPaymentTest::Result.new(
      success: true, tx_hash: "0x#{"cd" * 32}", message: "送金しました"
    )
    allow(Payments::EthereumPaymentTest).to receive(:call).and_return(result)

    expect {
      post ethereum_usdc_payment_test_supplier_path(supplier)
    }.to change {
      AuditLog.where(action: "ethereum_usdc_payment_test", result: "success").count
    }.by(1)
    expect(response).to redirect_to(suppliers_path)
    expect(flash[:notice]).to include("0x#{"cd" * 32}")
    expect(Payments::EthereumPaymentTest).to have_received(:call)
      .with(address: supplier.ethereum_payment_address, token: "USDC")
    audit = AuditLog.where(action: "ethereum_usdc_payment_test").last
    expect(audit.details["token"]).to eq("USDC")
    expect(audit.details["network"]).to eq("ethereum_sepolia_testnet")
  end

  it "ethereum_usdt_payment_test redirects with alert and records a failure audit log" do
    supplier = suppliers(:sup_one)
    result = Payments::EthereumPaymentTest::Result.new(
      success: false, tx_hash: nil, message: "残高不足です"
    )
    allow(Payments::EthereumPaymentTest).to receive(:call).and_return(result)

    expect {
      post ethereum_usdt_payment_test_supplier_path(supplier)
    }.to change {
      AuditLog.where(action: "ethereum_usdt_payment_test", result: "failure").count
    }.by(1)
    expect(response).to redirect_to(suppliers_path)
    expect(flash[:alert]).to include("残高不足です")
  end

  it "create and update accept solana_payment_address" do
    post suppliers_path, params: { supplier: {
      code: "SUP-102", name: "USDC仕入先",
      solana_payment_address: "FVen3X669xLzsi6N2V91DoiyzHzg1uAgqiT8jZ9nS96Z"
    } }
    supplier = Supplier.find_by!(code: "SUP-102")
    expect(supplier.solana_payment_address).to eq("FVen3X669xLzsi6N2V91DoiyzHzg1uAgqiT8jZ9nS96Z")

    patch supplier_path(supplier), params: { supplier: { solana_payment_address: "invalid" } }
    expect(supplier.reload.solana_payment_address).to eq("FVen3X669xLzsi6N2V91DoiyzHzg1uAgqiT8jZ9nS96Z")
  end

  it "usdc_payment_test redirects with notice and records an audit log on success" do
    supplier = suppliers(:sup_one)
    supplier.update!(solana_payment_address: "FVen3X669xLzsi6N2V91DoiyzHzg1uAgqiT8jZ9nS96Z")
    result = Payments::UsdcPaymentTest::Result.new(
      success: true, signature: "sig123", message: "送金しました"
    )
    allow(Payments::UsdcPaymentTest).to receive(:call)
      .with(address: "FVen3X669xLzsi6N2V91DoiyzHzg1uAgqiT8jZ9nS96Z").and_return(result)

    expect {
      post usdc_payment_test_supplier_path(supplier)
    }.to change { AuditLog.where(action: "usdc_payment_test", result: "success").count }.by(1)
    expect(response).to redirect_to(suppliers_path)
    expect(flash[:notice]).to include("sig123")
    audit = AuditLog.where(action: "usdc_payment_test").last
    expect(audit.details["signature"]).to eq("sig123")
    expect(audit.details.to_s).not_to include("FVen3X669xLzsi6N2V91DoiyzHzg1uAgqiT8jZ9nS96Z")
  end

  it "usdc_payment_test redirects with alert and records a failure audit log" do
    supplier = suppliers(:sup_one)
    result = Payments::UsdcPaymentTest::Result.new(
      success: false, signature: nil, message: "残高不足です"
    )
    allow(Payments::UsdcPaymentTest).to receive(:call).and_return(result)

    expect {
      post usdc_payment_test_supplier_path(supplier)
    }.to change { AuditLog.where(action: "usdc_payment_test", result: "failure").count }.by(1)
    expect(response).to redirect_to(suppliers_path)
    expect(flash[:alert]).to include("残高不足です")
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
