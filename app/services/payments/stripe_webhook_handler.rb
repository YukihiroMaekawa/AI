# frozen_string_literal: true

require "openssl"

# Stripe Webhook の受信処理。署名（Stripe-Signature）を検証してから、
# Checkout Session の完了・失敗を注文の決済状態へ反映する。
# 署名シークレットは環境変数 STRIPE_WEBHOOK_SECRET から読み、未設定なら
# 受け付けない（fail-closed）。金額は注文金額と一致した場合だけ
# 決済済みにし、再送されても二重に反映しない（注文側で冪等）。
class Payments::StripeWebhookHandler
  Result = Struct.new(:success, :message, keyword_init: true) do
    def success?
      success
    end
  end

  # 署名タイムスタンプの許容ずれ（秒）。古い署名の再送を弾く
  SIGNATURE_TOLERANCE_SECONDS = 300

  def self.call(payload:, signature:, secret: ENV["STRIPE_WEBHOOK_SECRET"])
    new(payload: payload, signature: signature, secret: secret).call
  end

  def initialize(payload:, signature:, secret:)
    @payload = payload.to_s
    @signature = signature.to_s
    @secret = secret
  end

  def call
    return failure("STRIPE_WEBHOOK_SECRET が設定されていません") if @secret.blank?
    return failure("署名が正しくありません") unless signature_valid?

    event = JSON.parse(@payload)
    apply_event(event)
    Result.new(success: true, message: nil)
  rescue JSON::ParserError
    failure("ペイロードを読み取れませんでした")
  end

  private

  def failure(message)
    Result.new(success: false, message: message)
  end

  # Stripe-Signature: t=<timestamp>,v1=<hmac> 形式。
  # HMAC-SHA256(secret, "<timestamp>.<payload>") と定数時間で比較する
  def signature_valid?
    parts = @signature.split(",").filter_map do |part|
      key, value = part.split("=", 2)
      [ key, value ] if key && value
    end.to_h
    timestamp = parts["t"].to_i
    return false if timestamp.zero? || parts["v1"].blank?
    return false if (Time.current.to_i - timestamp).abs > SIGNATURE_TOLERANCE_SECONDS

    expected = OpenSSL::HMAC.hexdigest("SHA256", @secret, "#{timestamp}.#{@payload}")
    expected.bytesize == parts["v1"].bytesize &&
      ActiveSupport::SecurityUtils.secure_compare(expected, parts["v1"])
  end

  def apply_event(event)
    session = event.dig("data", "object") || {}
    order = find_order(session)
    return unless order

    case event["type"]
    when "checkout.session.completed", "checkout.session.async_payment_succeeded"
      # completed でも非同期決済の未完了（payment_status が unpaid）は待つ
      return unless session["payment_status"] == "paid"

      paid = order.mark_card_payment_paid!(
        amount: session["amount_total"].to_i,
        payment_intent_id: session["payment_intent"]
      )
      # 金額不一致などで決済済みにできなければ失敗として見せる
      order.mark_card_payment_failed! if !paid && order.credit_card?
    when "checkout.session.async_payment_failed", "checkout.session.expired"
      order.mark_card_payment_failed!
    end
  end

  # セッションIDを正とし、明細変更でセッションを破棄した後に届いた
  # 完了通知は metadata の注文番号で引く（金額一致の検証は注文側で行う）
  def find_order(session)
    Order.find_by(stripe_checkout_session_id: session["id"]) ||
      Order.find_by(order_number: session.dig("metadata", "order_number"))
  end
end
