# frozen_string_literal: true

# カード登録の完了反映。Checkout（setup モード）のセッションを確認し、
# 保存された Stripe Customer / PaymentMethod を注文に記録したうえで、
# 1円与信を取ってすぐに取り消す。与信・取り消しの成否は
# CardPaymentHistory に残す。
#
# 入口は2つ（どちらから来ても冪等）:
# - Checkout からの戻り（OrderCardPaymentsController#complete）
# - Webhook の checkout.session.completed（Payments::StripeWebhookHandler）
class Payments::CardRegistrationCompleter
  Result = Struct.new(:success, :message, keyword_init: true) do
    def success?
      success
    end
  end

  def self.call(order:, session_id:, client: Payments::StripeClient.new)
    new(order: order, session_id: session_id, client: client).call
  end

  def initialize(order:, session_id:, client:)
    @order = order
    @session_id = session_id
    @client = client
  end

  def call
    return failure("STRIPE_SECRET_KEY が未設定のためカード登録は利用できません") unless @client.enabled?
    return Result.new(success: true, message: nil) if already_completed?

    session = @client.retrieve_checkout_session(@session_id)
    registration = extract_registration(session)
    return failure("カード登録が完了していません") unless registration

    @order.record_card_registration!(**registration)
    authorize_and_cancel
  rescue Payments::StripeClient::Error => e
    failure(e.message)
  end

  private

  # 既に同じセッションで登録・与信まで済んでいれば何もしない
  # （戻りと Webhook の両方から呼ばれても与信を二重に取らない）
  def already_completed?
    @order.card_registered? && @order.card_authorized_at.present? &&
      @order.stripe_setup_session_id.blank?
  end

  # セッションから保存先（Customer / PaymentMethod）を取り出す。
  # setup モードで SetupIntent が成功している場合だけ登録済みとみなす
  def extract_registration(session)
    return nil unless session["mode"] == "setup"

    setup_intent = session["setup_intent"]
    setup_intent = { "id" => setup_intent } if setup_intent.is_a?(String)
    return nil unless setup_intent.is_a?(Hash) && setup_intent["status"] == "succeeded"

    customer_id = session["customer"].presence || setup_intent["customer"].presence
    payment_method_id = setup_intent["payment_method"].presence
    return nil if customer_id.blank? || payment_method_id.blank?

    { customer_id: customer_id, payment_method_id: payment_method_id }
  end

  # 1円与信（capture_method: manual）→ 取り消し。
  # 与信が失敗してもカード自体は保存済みのため、登録は成功として返し、
  # 失敗は履歴とメッセージで見せる（出庫後の決済で改めて判定される）
  def authorize_and_cancel
    intent = @client.create_payment_intent(
      amount: Order::AUTHORIZATION_AMOUNT,
      customer_id: @order.stripe_customer_id,
      payment_method_id: @order.stripe_payment_method_id,
      order_number: @order.order_number, purpose: "authorization",
      capture_method: "manual", off_session: true
    )
    record_history(kind: :authorization, status: :succeeded,
                   payment_intent_id: intent["id"])
    @order.record_card_authorized!
    cancel_authorization(intent["id"])
  rescue Payments::StripeClient::Error => e
    record_history(kind: :authorization, status: :failed,
                   payment_intent_id: e.payment_intent_id, message: e.message)
    Result.new(success: true,
               message: "カードを登録しましたが、1円与信に失敗しました（#{e.message}）")
  end

  def cancel_authorization(payment_intent_id)
    @client.cancel_payment_intent(payment_intent_id)
    record_history(kind: :authorization_cancellation, status: :succeeded,
                   payment_intent_id: payment_intent_id)
    Result.new(success: true, message: nil)
  rescue Payments::StripeClient::Error => e
    record_history(kind: :authorization_cancellation, status: :failed,
                   payment_intent_id: payment_intent_id, message: e.message)
    Result.new(success: true,
               message: "1円与信の取り消しに失敗しました（#{e.message}）")
  end

  def record_history(kind:, status:, payment_intent_id:, message: nil)
    @order.card_payment_histories.create!(
      kind: kind, status: status, amount: Order::AUTHORIZATION_AMOUNT,
      stripe_payment_intent_id: payment_intent_id, message: message
    )
  end

  def failure(message)
    Result.new(success: false, message: message)
  end
end
