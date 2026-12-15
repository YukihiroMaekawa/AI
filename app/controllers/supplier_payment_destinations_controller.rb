# frozen_string_literal: true

# 仕入先の支払い先への支払いテスト（テスト用ネットワークへ少額送金）。
# 通貨とアドレスだけを共通入口へ渡し、チェーンは意識しない。
# 連打防止にユーザー＋支払い先単位のレート制限を掛ける。
#
# 監査は試行開始を送金前に先に記録し、結果を後から別行で記録する。
# 送金後に例外やプロセス停止があっても「試行した事実」が残り、
# 結果不明のまま再送して二重送金する事態を追跡できるようにするため。
class SupplierPaymentDestinationsController < ApplicationController
  RATE_LIMIT_PER_MINUTE = 5
  RATE_LIMIT_KEY_PREFIX = "payment_test_rate_limit"

  # POST /suppliers/:supplier_id/payment_destinations/:id/payment_test
  def payment_test
    supplier = Supplier.find(params[:supplier_id])
    destination = supplier.payment_destinations.find(params[:id])
    return redirect_rate_limited unless rate_limit_allowed?(destination)

    record_payment_test_audit_log(supplier, destination, result: "started",
                                  message: "支払いテストを開始しました")
    result = execute_payment_test(supplier, destination)
    record_payment_test_audit_log(supplier, destination,
                                  result: result.success? ? "success" : "failure",
                                  tx_id: result.tx_id, message: result.message)
    redirect_to suppliers_path, flash_for(result)
  end

  private

  # 想定外の例外でも500にせず、送信済みの可能性を伝えて失敗として返す。
  # 例外の詳細は画面に出さずログへ残す（開始行と合わせて追跡する）
  def execute_payment_test(supplier, destination)
    Payments::PaymentTest.call(currency: destination.currency,
                               address: destination.address)
  rescue => e
    Rails.logger.error(
      "支払いテストで予期しないエラーが発生しました " \
      "(supplier=#{supplier.code}): #{e.class}: #{e.message}"
    )
    Payments::PaymentTest::Result.new(
      success: false, tx_id: nil,
      message: "予期しないエラーが発生しました。送信済みの可能性もあるため、" \
               "再送前に監査ログと着金を確認してください"
    )
  end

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
    elsif result.tx_id.present?
      { alert: "支払いテストに失敗しました: #{result.message}（取引ID: #{result.tx_id}）" }
    else
      { alert: "支払いテストに失敗しました: #{result.message}" }
    end
  end

  # 試行開始／結果を監査ログへ残す（アドレス自体は複製しない）。
  # count_change! でリクエスト行との二重記録を防ぐ
  def record_payment_test_audit_log(supplier, destination, result:, message:, tx_id: nil)
    AuditLog.record!(
      channel: AuditContext.channel, feature: "suppliers", action: "payment_test",
      result: result,
      subject: supplier,
      subject_label: "仕入先 #{supplier.code}",
      ip_address: AuditContext.ip_address,
      http_method: AuditContext.http_method, path: AuditContext.path,
      details: {
        "supplier_code" => supplier.code,
        "currency" => destination.currency,
        "amount" => Payments::PaymentTest::AMOUNT,
        "tx_id" => tx_id,
        "message" => message
      }
    )
    AuditContext.count_change!
  rescue => e
    Rails.logger.error("監査ログの記録に失敗しました: #{e.class}: #{e.message}")
  end
end
