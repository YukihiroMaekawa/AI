# frozen_string_literal: true

# 注文のカード決済開始（入口は注文一覧の「決済する」ボタン）。
# Stripe Checkout Session を作成し、ホスト型 Checkout 画面へ遷移させる。
# 決済結果は Webhook（StripeWebhooksController）で受け取る。
class OrderCardPaymentsController < ApplicationController
  def create
    order = Order.find(params[:order_id])
    result = Payments::CardPaymentCheckout.call(
      order: order,
      success_url: orders_url,
      cancel_url: orders_url
    )
    if result.success?
      inertia_location(result.checkout_url)
    else
      redirect_to orders_path, alert: result.message
    end
  end
end
