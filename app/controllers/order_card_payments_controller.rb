# frozen_string_literal: true

# 注文のカード登録（入口は注文登録直後と注文一覧の「カード登録」ボタン）。
# Stripe Checkout（setup モード）へ遷移させ、戻ってきたら登録完了を
# 反映して1円与信→取り消しまで行う。Webhook でも同じ反映を行う
# （StripeWebhooksController）。出庫後の決済はバッチ
# （CardPaymentBatchJob）が担う。
class OrderCardPaymentsController < ApplicationController
  def create
    order = Order.find(params[:order_id])
    result = Payments::CardRegistrationCheckout.call(
      order: order,
      success_url: complete_order_card_payment_url(
        order, session_id: "{CHECKOUT_SESSION_ID}"
      ),
      cancel_url: orders_url
    )
    if result.success?
      inertia_location(result.checkout_url)
    else
      redirect_to orders_path, alert: result.message
    end
  end

  # Checkout からの戻り。セッションを確認して登録完了を反映する
  def complete
    order = Order.find(params[:order_id])
    result = Payments::CardRegistrationCompleter.call(
      order: order, session_id: params[:session_id]
    )
    if result.success? && result.message.blank?
      redirect_to orders_path, notice: "カードを登録し、1円与信を取り消しました"
    else
      redirect_to orders_path, alert: result.message
    end
  end
end
