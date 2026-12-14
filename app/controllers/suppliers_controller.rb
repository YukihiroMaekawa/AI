# frozen_string_literal: true

class SuppliersController < ApplicationController
  include MasterCrud

  master_crud Supplier,
              permitted: %i[code name address usdt_payment_address ethereum_payment_address],
              immutable: %i[code]

  def index
    scope = Supplier.search(**filter_params_for(Supplier))
    render_paginated_master_index("suppliers/index", :suppliers, scope) do |suppliers|
      suppliers.map { |supplier| serialize(supplier) }
    end
  end

  def new
    render inertia: "suppliers/new", props: {
      supplier: { code: "", name: "", address: "", usdt_payment_address: "",
                  ethereum_payment_address: "" }
    }
  end

  def edit
    supplier = Supplier.find(params[:id])
    render inertia: "suppliers/edit", props: { supplier: serialize(supplier) }
  end

  # POST /suppliers/:id/payment_test
  # テストネットへ少額USDTを送金し、結果を flash で表示する
  def payment_test
    supplier = Supplier.find(params[:id])
    result = Payments::UsdtPaymentTest.call(supplier: supplier)
    record_payment_test_audit_log(
      supplier, result, action: "payment_test",
      details: { "amount_usdt" => Payments::UsdtPaymentTest::AMOUNT_USDT,
                 "network" => "tron_nile_testnet" }
    )
    redirect_to suppliers_path, flash_for(result)
  end

  # POST /suppliers/:id/ethereum_usdt_payment_test
  # Sepoliaテストネットへ少額USDTを送金し、結果を flash で表示する
  def ethereum_usdt_payment_test
    ethereum_payment_test("USDT")
  end

  # POST /suppliers/:id/ethereum_usdc_payment_test
  # Sepoliaテストネットへ少額USDCを送金し、結果を flash で表示する
  def ethereum_usdc_payment_test
    ethereum_payment_test("USDC")
  end

  private

  def ethereum_payment_test(token)
    supplier = Supplier.find(params[:id])
    result = Payments::EthereumPaymentTest.call(
      address: supplier.ethereum_payment_address, token: token
    )
    record_payment_test_audit_log(
      supplier, result, action: "ethereum_#{token.downcase}_payment_test",
      details: { "token" => token, "amount" => Payments::EthereumPaymentTest::AMOUNT,
                 "network" => "ethereum_sepolia_testnet" }
    )
    redirect_to suppliers_path, flash_for(result)
  end

  def flash_for(result)
    if result.success?
      { notice: "#{result.message}（トランザクションハッシュ: #{result.tx_hash}）" }
    else
      { alert: "支払いテストに失敗しました: #{result.message}" }
    end
  end

  # 支払いテストの実行を監査ログへ残す（アドレス自体は複製しない）。
  # count_change! でリクエスト行との二重記録を防ぐ
  def record_payment_test_audit_log(supplier, result, action:, details:)
    AuditLog.record!(
      channel: AuditContext.channel, feature: "suppliers", action: action,
      result: result.success? ? "success" : "failure",
      subject: supplier,
      subject_label: "仕入先 #{supplier.code}",
      ip_address: AuditContext.ip_address,
      http_method: AuditContext.http_method, path: AuditContext.path,
      details: details.merge(
        "supplier_code" => supplier.code,
        "tx_hash" => result.tx_hash,
        "message" => result.message
      )
    )
    AuditContext.count_change!
  rescue => e
    Rails.logger.error("監査ログの記録に失敗しました: #{e.class}: #{e.message}")
  end

  def serialize(supplier)
    {
      id: supplier.id,
      code: supplier.code,
      name: supplier.name,
      address: supplier.address || "",
      usdt_payment_address: supplier.usdt_payment_address || "",
      payment_testable: supplier.payment_testable?,
      ethereum_payment_address: supplier.ethereum_payment_address || "",
      ethereum_payment_testable: supplier.ethereum_payment_testable?
    }
  end
end
