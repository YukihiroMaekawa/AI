# frozen_string_literal: true

# Stripe Webhook の受信口（未ログインで開く。認証は署名検証で行う）。
# 検証と注文への反映は Payments::StripeWebhookHandler が担う。
class StripeWebhooksController < ApplicationController
  skip_before_action :require_login
  skip_before_action :authorize_screen
  skip_before_action :verify_authenticity_token

  def create
    result = Payments::StripeWebhookHandler.call(
      payload: request.raw_post,
      signature: request.headers["Stripe-Signature"]
    )
    if result.success?
      head :ok
    else
      render json: { error: result.message }, status: :bad_request
    end
  end
end
