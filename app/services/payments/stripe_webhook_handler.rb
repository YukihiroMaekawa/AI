# frozen_string_literal: true

require "openssl"

# Stripe Webhook の受信処理。署名（Stripe-Signature）を検証してから、
# カード登録の完了と決済結果を注文へ反映する。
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

  def self.call(payload:, signature:, secret: ENV["STRIPE_WEBHOOK_SECRET"],
                completer_class: Payments::CardRegistrationCompleter)
    new(payload: payload, signature: signature, secret: secret,
        completer_class: completer_class).call
  end

  def initialize(payload:, signature:, secret:, completer_class:)
    @payload = payload.to_s
    @signature = signature.to_s
    @secret = secret
    @completer_class = completer_class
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
    object = event.dig("data", "object") || {}
    case event["type"]
    when "checkout.session.completed"
      complete_card_registration(object)
    when "payment_intent.succeeded"
      apply_charge_succeeded(object)
    when "payment_intent.payment_failed"
      apply_charge_failed(object)
    end
  end

  # カード登録（setup モード）の完了。反映と1円与信→取り消しは
  # Completer が担う（Checkout からの戻りと冪等に共存する）
  def complete_card_registration(session)
    return unless session["mode"] == "setup"

    order = Order.find_by(stripe_setup_session_id: session["id"]) ||
            Order.find_by(order_number: session.dig("metadata", "order_number"))
    return unless order

    @completer_class.call(order: order, session_id: session["id"])
  end

  # バッチ決済の成功通知（同期応答で反映済みの場合は何もしない）。
  # 1円与信（purpose: authorization）は決済ではないため対象外
  def apply_charge_succeeded(intent)
    order = charge_order(intent)
    return unless order
    return if order.card_payment_histories.charge.status_succeeded
                   .exists?(stripe_payment_intent_id: intent["id"])

    amount = intent["amount_received"].to_i
    return unless order.mark_card_payment_paid!(
      amount: amount, payment_intent_id: intent["id"]
    )

    order.card_payment_histories.create!(
      kind: :charge, status: :succeeded, amount: amount,
      stripe_payment_intent_id: intent["id"]
    )
  end

  # バッチ決済の失敗通知（同期応答で反映済みの場合は何もしない）。
  # 入金データは作らない
  def apply_charge_failed(intent)
    order = charge_order(intent)
    return unless order
    return if order.card_payment_histories.charge
                   .exists?(stripe_payment_intent_id: intent["id"])

    message = intent.dig("last_payment_error", "message")
    order.card_payment_histories.create!(
      kind: :charge, status: :failed, amount: intent["amount"].to_i,
      stripe_payment_intent_id: intent["id"], message: message
    )
    order.mark_card_payment_failed!
  end

  def charge_order(intent)
    return nil unless intent.dig("metadata", "purpose") == "charge"

    Order.find_by(order_number: intent.dig("metadata", "order_number"))
  end
end
