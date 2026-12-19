# frozen_string_literal: true

# 出庫後のカード決済（1注文分）。全て出庫された注文を、登録済みカードで
# 注文金額（クーポン・ポイント割引後の税込合計）だけ決済する。
# 与信が切れていても保存済みカードで新たに PaymentIntent を作るため
# 問題ない。成否は CardPaymentHistory に残し、成功したときだけ
# 入金データ（OrderPayment）を作る。失敗した注文は再試行しない
# （対象抽出 Order.card_charge_targets が決済失敗を除く）。
#
# 金額の正は注文（Orders::OrderAmount）で、ここでは再計算しない。
# 決済できる条件の判定も注文（OrderCardPayment）が正。
class Payments::CardCharge
  Result = Struct.new(:success, :message, keyword_init: true) do
    def success?
      success
    end
  end

  def self.call(order:, client: Payments::StripeClient.new)
    new(order: order, client: client).call
  end

  def initialize(order:, client:)
    @order = order
    @client = client
  end

  def call
    # キー未設定は設定不備であり注文の決済失敗ではないため、状態は変えない
    return failure("STRIPE_SECRET_KEY が未設定のためカード決済は利用できません") unless @client.enabled?
    return failure(@order.card_charge_unavailable_reason) unless @order.card_chargeable?

    intent = @client.create_payment_intent(
      amount: @order.total_amount,
      customer_id: @order.stripe_customer_id,
      payment_method_id: @order.stripe_payment_method_id,
      order_number: @order.order_number, purpose: "charge",
      off_session: true
    )
    apply_intent(intent)
  rescue Payments::StripeClient::Error => e
    record_failure(payment_intent_id: e.payment_intent_id, message: e.message)
    failure(e.message)
  end

  private

  def apply_intent(intent)
    amount = intent["amount_received"].to_i
    if intent["status"] == "succeeded" &&
       @order.mark_card_payment_paid!(amount: amount, payment_intent_id: intent["id"])
      record_history(status: :succeeded, amount: amount,
                     payment_intent_id: intent["id"])
      return Result.new(success: true, message: nil)
    end

    message = failure_message(intent, amount)
    record_failure(payment_intent_id: intent["id"], message: message)
    failure(message)
  end

  def failure_message(intent, amount)
    return "決済金額が注文金額と一致しませんでした" if intent["status"] == "succeeded"

    intent.dig("last_payment_error", "message").presence ||
      "決済が完了しませんでした（#{intent["status"]}）"
  end

  # 失敗は履歴に残して決済失敗にし、入金データは作らない
  def record_failure(payment_intent_id:, message:)
    record_history(status: :failed, amount: @order.total_amount || 0,
                   payment_intent_id: payment_intent_id, message: message)
    @order.mark_card_payment_failed!
  end

  def record_history(status:, amount:, payment_intent_id:, message: nil)
    @order.card_payment_histories.create!(
      kind: :charge, status: status, amount: amount,
      stripe_payment_intent_id: payment_intent_id, message: message
    )
  end

  def failure(message)
    Result.new(success: false, message: message)
  end
end
