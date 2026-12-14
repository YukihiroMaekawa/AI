# frozen_string_literal: true

# 仕入先の支払い先への支払いテスト（テスト用ネットワークへ少額送金）。
# 通貨とアドレスだけを共通入口へ渡し、チェーンは意識しない。
# 連打防止にユーザー＋支払い先単位のレート制限を掛ける。
class SupplierPaymentDestinationsController < ApplicationController
  RATE_LIMIT_PER_MINUTE = 5
  RATE_LIMIT_KEY_PREFIX = "payment_test_rate_limit"

  # POST /suppliers/:supplier_id/payment_destinations/:id/payment_test
  def payment_test
    supplier = Supplier.find(params[:supplier_id])
    destination = supplier.payment_destinations.find(params[:id])
    return redirect_rate_limited unless rate_limit_allowed?(destination)

    result = Payments::PaymentTest.call(currency: destination.currency,
                                        address: destination.address)
    record_payment_test_audit_log(supplier, destination, result)
    redirect_to suppliers_path, flash_for(result)
  end

  private

  def rate_limit_allowed?(destination)
    ApiRateLimiter.check("#{current_user.id}:#{destination.id}",
                         limit: RATE_LIMIT_PER_MINUTE,
                         key_prefix: RATE_LIMIT_KEY_PREFIX).allowed?
  end

  def redirect_rate_limited
    redirect_to suppliers_path,
                alert: "支払いテストの実行が多すぎます。しばらく待ってから再試行してください"
  end

  def flash_for(result)
    if result.success?
      { notice: "#{result.message}（取引ID: #{result.tx_id}）" }
    else
      { alert: "支払いテストに失敗しました: #{result.message}" }
    end
  end

  # 実行を監査ログへ残す（アドレス自体は複製しない）。
  # count_change! でリクエスト行との二重記録を防ぐ
  def record_payment_test_audit_log(supplier, destination, result)
    AuditLog.record!(
      channel: AuditContext.channel, feature: "suppliers", action: "payment_test",
      result: result.success? ? "success" : "failure",
      subject: supplier,
      subject_label: "仕入先 #{supplier.code}",
      ip_address: AuditContext.ip_address,
      http_method: AuditContext.http_method, path: AuditContext.path,
      details: {
        "supplier_code" => supplier.code,
        "currency" => destination.currency,
        "amount" => Payments::PaymentTest::AMOUNT,
        "tx_id" => result.tx_id,
        "message" => result.message
      }
    )
    AuditContext.count_change!
  rescue => e
    Rails.logger.error("監査ログの記録に失敗しました: #{e.class}: #{e.message}")
  end
end
