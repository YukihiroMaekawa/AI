# frozen_string_literal: true

require "rails_helper"
require "openssl"

RSpec.describe "Order card payments" do
  def build_order(order_number: "ORD-REQ-PAY-1")
    variant = create_product(code: "REQ-#{order_number}", price: 1000, tax_rate: 10)
    create_order_with_line(order_number: order_number, product: variant, quantity: 1)
  end

  it "redirects to the Stripe Checkout url via inertia location" do
    order = build_order
    result = Payments::CardPaymentCheckout::Result.new(
      success: true, checkout_url: "https://checkout.example/cs_test_1", message: nil
    )
    allow(Payments::CardPaymentCheckout).to receive(:call).and_return(result)

    post order_card_payment_path(order), headers: { "X-Inertia" => "true" }

    expect(response).to have_http_status(:conflict)
    expect(response.headers["X-Inertia-Location"]).to eq("https://checkout.example/cs_test_1")
    expect(Payments::CardPaymentCheckout).to have_received(:call)
      .with(order: order, success_url: orders_url, cancel_url: orders_url)
  end

  it "redirects back to the list with an alert when checkout cannot start" do
    order = build_order
    result = Payments::CardPaymentCheckout::Result.new(
      success: false, checkout_url: nil,
      message: "STRIPE_SECRET_KEY が未設定のためカード決済は利用できません"
    )
    allow(Payments::CardPaymentCheckout).to receive(:call).and_return(result)

    post order_card_payment_path(order)

    expect(response).to redirect_to(orders_path)
    follow_redirect!
    expect(response.body).to include("STRIPE_SECRET_KEY が未設定")
  end

  it "index exposes payment status and whether card payment is enabled" do
    build_order

    get orders_path

    expect(inertia_props.fetch("card_payment_enabled")).to eq(false)
    row = inertia_props.fetch("orders").find { |o| o["order_number"] == "ORD-REQ-PAY-1" }
    expect(row["payment_status"]).to eq("unpaid")
    expect(row["payment_status_label"]).to eq("未決済")
    expect(row["card_payment_payable"]).to eq(true)
  end

  describe "Stripe webhook endpoint", :unauthenticated do
    around do |example|
      original = ENV["STRIPE_WEBHOOK_SECRET"]
      ENV["STRIPE_WEBHOOK_SECRET"] = "whsec_test_dummy"
      example.run
    ensure
      original ? ENV["STRIPE_WEBHOOK_SECRET"] = original : ENV.delete("STRIPE_WEBHOOK_SECRET")
    end

    def signed_post(payload, secret: "whsec_test_dummy")
      timestamp = Time.current.to_i
      digest = OpenSSL::HMAC.hexdigest("SHA256", secret, "#{timestamp}.#{payload}")
      post stripe_webhook_path, params: payload,
           headers: { "CONTENT_TYPE" => "application/json",
                      "Stripe-Signature" => "t=#{timestamp},v1=#{digest}" }
    end

    it "accepts a signed completion event without login and marks the order paid" do
      variant = create_product(code: "REQ-WH-1", price: 1000, tax_rate: 10)
      order = create_order_with_line(order_number: "ORD-REQ-WH-1", product: variant, quantity: 1)
      order.update!(stripe_checkout_session_id: "cs_test_req")
      payload = JSON.generate(
        type: "checkout.session.completed",
        data: { object: { id: "cs_test_req", payment_status: "paid", amount_total: 1100,
                          payment_intent: "pi_test_req",
                          metadata: { order_number: order.order_number } } }
      )

      signed_post(payload)

      expect(response).to have_http_status(:ok)
      expect(order.reload.payment_status).to eq("paid")
      expect(order.paid_amount).to eq(1100)
    end

    it "rejects a bad signature" do
      payload = JSON.generate(type: "checkout.session.completed", data: { object: {} })

      signed_post(payload, secret: "whsec_wrong")

      expect(response).to have_http_status(:bad_request)
    end
  end
end
