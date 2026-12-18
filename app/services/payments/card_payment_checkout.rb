# frozen_string_literal: true

# 注文のカード決済開始。Stripe Checkout Session を注文金額
# （クーポン・ポイント割引後の税込合計）で作成し、セッションIDを
# 注文に記録して、Checkout 画面のURLを返す。決済結果の反映は
# Webhook（Payments::StripeWebhookHandler）が担う。
#
# 金額の正は注文（Orders::OrderAmount）で、ここでは再計算しない。
# 決済できる条件の判定も注文（OrderCardPayment）が正。
class Payments::CardPaymentCheckout
  Result = Struct.new(:success, :checkout_url, :message, keyword_init: true) do
    def success?
      success
    end
  end

  def self.call(order:, success_url:, cancel_url:, client: Payments::StripeClient.new)
    new(order: order, success_url: success_url, cancel_url: cancel_url, client: client).call
  end

  def initialize(order:, success_url:, cancel_url:, client:)
    @order = order
    @success_url = success_url
    @cancel_url = cancel_url
    @client = client
  end

  def call
    return failure("STRIPE_SECRET_KEY が未設定のためカード決済は利用できません") unless @client.enabled?
    return failure(@order.card_payment_unpayable_reason) unless @order.card_payment_payable?

    session = @client.create_checkout_session(
      amount: @order.total_amount, order_number: @order.order_number,
      success_url: @success_url, cancel_url: @cancel_url
    )
    @order.record_checkout_session!(session.fetch("id"))
    Result.new(success: true, checkout_url: session.fetch("url"), message: nil)
  rescue Payments::StripeClient::Error => e
    failure(e.message)
  rescue KeyError
    failure("Stripe API の応答を読み取れませんでした")
  end

  private

  def failure(message)
    Result.new(success: false, checkout_url: nil, message: message)
  end
end
