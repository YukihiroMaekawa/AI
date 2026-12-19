# frozen_string_literal: true

# 注文のカード登録開始。Stripe Checkout（setup モード）のセッションを
# 作成し、セッションIDを注文に記録して、Checkout 画面のURLを返す。
# 登録完了の反映（カード保存＋1円与信→取り消し）は
# Payments::CardRegistrationCompleter が担う。
#
# 登録できる条件の判定は注文（OrderCardPayment）が正。
class Payments::CardRegistrationCheckout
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
    return failure("STRIPE_SECRET_KEY が未設定のためカード登録は利用できません") unless @client.enabled?
    unless @order.card_registration_required?
      return failure(@order.card_registration_unavailable_reason)
    end

    session = @client.create_setup_checkout_session(
      order_number: @order.order_number,
      success_url: @success_url, cancel_url: @cancel_url,
      customer_id: @order.stripe_customer_id
    )
    @order.record_setup_session!(session.fetch("id"))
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
