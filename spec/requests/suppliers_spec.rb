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

  it "index displays the server-detected payment destination network" do
    supplier = suppliers(:sup_one)
    supplier.payment_destinations.create!(
      currency: "USDT", address: "TMVQGm1qAQYVdetCeGRRkTWYYrLXuHK2HC"
    )

    get suppliers_path

    destinations = inertia_props.fetch("suppliers")
                              .find { |row| row["code"] == supplier.code }
                              .fetch("payment_destinations")
    expect(destinations.first.fetch("network")).to eq("TRON")
  end

  it "detects a payment destination network through the read-only audited endpoint" do
    get network_suppliers_path, params: {
      address: "FVen3X669xLzsi6N2V91DoiyzHzg1uAgqiT8jZ9nS96Z"
    }

    expect(response).to have_http_status(:success)
    expect(response.parsed_body).to eq("network" => "SOLANA")
    audit = AuditLog.where(feature: "suppliers", action: "network").last
    expect(audit.result).to eq("success")
    expect(audit.path).to eq("/suppliers/network")
  end

  it "does not detect an unsupported payment destination address" do
    get network_suppliers_path, params: { address: "invalid" }

    expect(response.parsed_body).to eq("network" => nil)
  end

  it "create supplier with valid params" do
    expect {
      post suppliers_path, params: { supplier: {
        code: "SUP-100", name: "新規仕入先", address: "東京都新宿区1-1"
      } }
    }.to change { Supplier.count }.by(1)
    expect(response).to redirect_to(suppliers_path)
  end

  it "create and update accept closing_day and index shows its label" do
    post suppliers_path, params: { supplier: {
      code: "SUP-102", name: "締め日仕入先", closing_day: "20"
    } }
    supplier = Supplier.find_by!(code: "SUP-102")
    expect(supplier.closing_day).to eq(20)

    get suppliers_path
    expect(inertia_props.fetch("suppliers")
             .find { |row| row["code"] == "SUP-102" }["closing_day_label"]).to eq("20日")
    expect(inertia_props.fetch("suppliers")
             .find { |row| row["code"] == "SUP-001" }["closing_day_label"]).to eq("末日")

    patch supplier_path(supplier), params: { supplier: { closing_day: "31" } }
    expect(supplier.reload.closing_day).to eq(31)

    patch supplier_path(supplier), params: { supplier: { closing_day: "0" } }
    expect(supplier.reload.closing_day).to eq(31)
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
    }.to change { AuditLog.where(action: "payment_test", result: "started").count }.by(1)
      .and change { AuditLog.where(action: "payment_test", result: "success").count }.by(1)
    expect(response).to redirect_to(suppliers_path)
    expect(flash[:notice]).to include("ab" * 32)
    expect(Payments::PaymentTest).to have_received(:call)
      .with(currency: "USDT", address: "TMVQGm1qAQYVdetCeGRRkTWYYrLXuHK2HC")
    audits = AuditLog.where(action: "payment_test").order(:id).last(2)
    expect(audits.map(&:result)).to eq(%w[started success])
    expect(audits.first.details["tx_id"]).to be_nil
    expect(audits.first.details["message"]).to include("開始")
    audit = audits.last
    expect(audit.details["tx_id"]).to eq("ab" * 32)
    expect(audit.details["currency"]).to eq("USDT")
    expect(audits.map { |log| log.details.to_s }.join)
      .not_to include("TMVQGm1qAQYVdetCeGRRkTWYYrLXuHK2HC")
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
    }.to change { AuditLog.where(action: "payment_test", result: "started").count }.by(1)
      .and change { AuditLog.where(action: "payment_test", result: "failure").count }.by(1)
    expect(response).to redirect_to(suppliers_path)
    expect(flash[:alert]).to include("残高不足です")
  end

  it "payment_test records the attempt before sending and survives unexpected errors" do
    supplier = suppliers(:sup_one)
    destination = supplier.payment_destinations.create!(
      currency: "USDT", address: "TMVQGm1qAQYVdetCeGRRkTWYYrLXuHK2HC"
    )
    started_before_send = nil
    allow(Payments::PaymentTest).to receive(:call) do
      started_before_send =
        AuditLog.where(action: "payment_test", result: "started").count
      raise "boom"
    end
    allow(ApiRateLimiter).to receive(:check)
      .and_return(ApiRateLimiter::Result.new(allowed: true))

    expect {
      post payment_test_supplier_payment_destination_path(supplier, destination)
    }.to change { AuditLog.where(action: "payment_test", result: "failure").count }.by(1)
    # 試行開始は送金処理の前に記録されている
    expect(started_before_send).to eq(1)
    expect(response).to redirect_to(suppliers_path)
    expect(flash[:alert]).to include("予期しないエラー")
    expect(flash[:alert]).to include("再送前に監査ログと着金を確認")
    audit = AuditLog.where(action: "payment_test", result: "failure").last
    expect(audit.details["message"]).to include("予期しないエラー")
  end

  it "payment_test shows the transaction id on failure when one is known" do
    supplier = suppliers(:sup_one)
    destination = supplier.payment_destinations.create!(
      currency: "USDT", address: "0x7E5F4552091A69125d5DfCb7b8C2659029395Bdf"
    )
    result = Payments::PaymentTest::Result.new(
      success: false, tx_id: "0x#{"cd" * 32}",
      message: "応答を読み取れませんでした（送信済みの可能性もあります）"
    )
    allow(Payments::PaymentTest).to receive(:call).and_return(result)
    allow(ApiRateLimiter).to receive(:check)
      .and_return(ApiRateLimiter::Result.new(allowed: true))

    post payment_test_supplier_payment_destination_path(supplier, destination)
    expect(response).to redirect_to(suppliers_path)
    expect(flash[:alert]).to include("0x#{"cd" * 32}")
    audit = AuditLog.where(action: "payment_test", result: "failure").last
    expect(audit.details["tx_id"]).to eq("0x#{"cd" * 32}")
  end

  it "payment_test is rate limited" do
    supplier = suppliers(:sup_one)
    destination = supplier.payment_destinations.create!(
      currency: "USDT", address: "TMVQGm1qAQYVdetCeGRRkTWYYrLXuHK2HC"
    )
    allow(Payments::PaymentTest).to receive(:call)
    allow(ApiRateLimiter).to receive(:check)
      .and_return(ApiRateLimiter::Result.new(allowed: false, retry_after: 30))

    expect {
      post payment_test_supplier_payment_destination_path(supplier, destination)
    }.not_to change { AuditLog.where(action: "payment_test", result: "started").count }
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
