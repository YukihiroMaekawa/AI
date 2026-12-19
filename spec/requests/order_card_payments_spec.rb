# frozen_string_literal: true

require "rails_helper"
require "openssl"

RSpec.describe "Order card payments" do
  def build_order(order_number: "ORD-REQ-PAY-1")
    variant = create_product(code: "REQ-#{order_number}", price: 1000, tax_rate: 10)
    create_order_with_line(order_number: order_number, product: variant, quantity: 1)
  end

  it "redirects to the Stripe Checkout setup url via inertia location" do
    order = build_order
    result = Payments::CardRegistrationCheckout::Result.new(
      success: true, checkout_url: "https://checkout.example/cs_setup_1", message: nil
    )
    allow(Payments::CardRegistrationCheckout).to receive(:call).and_return(result)

    post order_card_payment_path(order), headers: { "X-Inertia" => "true" }

    expect(response).to have_http_status(:conflict)
    expect(response.headers["X-Inertia-Location"]).to eq("https://checkout.example/cs_setup_1")
    expect(Payments::CardRegistrationCheckout).to have_received(:call).with(
      order: order,
      success_url: complete_order_card_payment_url(order, session_id: "{CHECKOUT_SESSION_ID}"),
      cancel_url: orders_url
    )
  end

  it "redirects back to the list with an alert when registration cannot start" do
    order = build_order
    result = Payments::CardRegistrationCheckout::Result.new(
      success: false, checkout_url: nil,
      message: "STRIPE_SECRET_KEY が未設定のためカード登録は利用できません"
    )
    allow(Payments::CardRegistrationCheckout).to receive(:call).and_return(result)

    post order_card_payment_path(order)

    expect(response).to redirect_to(orders_path)
    follow_redirect!
    expect(response.body).to include("STRIPE_SECRET_KEY が未設定")
  end

  it "completes registration on return from Checkout" do
    order = build_order
    result = Payments::CardRegistrationCompleter::Result.new(success: true, message: nil)
    allow(Payments::CardRegistrationCompleter).to receive(:call).and_return(result)

    get complete_order_card_payment_path(order, session_id: "cs_setup_1")

    expect(response).to redirect_to(orders_path)
    expect(Payments::CardRegistrationCompleter).to have_received(:call)
      .with(order: order, session_id: "cs_setup_1")
  end

  it "shows an alert on return when registration did not complete" do
    order = build_order
    result = Payments::CardRegistrationCompleter::Result.new(
      success: true, message: "カードを登録しましたが、1円与信に失敗しました"
    )
    allow(Payments::CardRegistrationCompleter).to receive(:call).and_return(result)

    get complete_order_card_payment_path(order, session_id: "cs_setup_1")

    expect(response).to redirect_to(orders_path)
    follow_redirect!
    expect(response.body).to include("1円与信に失敗")
  end

  it "index exposes card registration state and whether it is enabled" do
    build_order

    get orders_path

    expect(inertia_props.fetch("card_payment_enabled")).to eq(false)
    row = inertia_props.fetch("orders").find { |o| o["order_number"] == "ORD-REQ-PAY-1" }
    expect(row["payment_status"]).to eq("unpaid")
    expect(row["payment_status_label"]).to eq("カード未登録")
    expect(row["card_registration_required"]).to eq(true)
    expect(row["order_payment"]).to be_nil
  end

  it "creating a credit-card order starts card registration when the key is configured" do
    variant = create_product(code: "REQ-CREATE-1", price: 1000, tax_rate: 10)
    allow(Payments::StripeClient).to receive(:enabled?).and_return(true)
    result = Payments::CardRegistrationCheckout::Result.new(
      success: true, checkout_url: "https://checkout.example/cs_setup_9", message: nil
    )
    allow(Payments::CardRegistrationCheckout).to receive(:call).and_return(result)

    post orders_path, params: {
      order: {
        order_number: "ORD-REQ-CREATE-1", customer_id: customers(:cus_one).id,
        used_points: 0, recipient_name: "テスト太郎",
        recipient_address: "東京都千代田区1-1-1", delivery_date: (Date.current + 7).iso8601,
        carrier: "yamato", payment_method: "credit_card",
        lines: [ { product_variant_id: variant.id, quantity: 1 } ]
      }
    }, headers: { "X-Inertia" => "true" }

    expect(response).to have_http_status(:conflict)
    expect(response.headers["X-Inertia-Location"]).to eq("https://checkout.example/cs_setup_9")
    expect(Order.find_by(order_number: "ORD-REQ-CREATE-1")).to be_present
  end

  it "creating an order does not start registration without the key" do
    variant = create_product(code: "REQ-CREATE-2", price: 1000, tax_rate: 10)
    allow(Payments::StripeClient).to receive(:enabled?).and_return(false)
    allow(Payments::CardRegistrationCheckout).to receive(:call)

    post orders_path, params: {
      order: {
        order_number: "ORD-REQ-CREATE-2", customer_id: customers(:cus_one).id,
        used_points: 0, recipient_name: "テスト太郎",
        recipient_address: "東京都千代田区1-1-1", delivery_date: (Date.current + 7).iso8601,
        carrier: "yamato", payment_method: "credit_card",
        lines: [ { product_variant_id: variant.id, quantity: 1 } ]
      }
    }

    expect(response).to redirect_to(orders_path)
    expect(Payments::CardRegistrationCheckout).not_to have_received(:call)
  end

  it "saves the order and alerts when card registration cannot start after create" do
    variant = create_product(code: "REQ-CREATE-3", price: 1000, tax_rate: 10)
    allow(Payments::StripeClient).to receive(:enabled?).and_return(true)
    result = Payments::CardRegistrationCheckout::Result.new(
      success: false, checkout_url: nil, message: "Stripe API でエラー"
    )
    allow(Payments::CardRegistrationCheckout).to receive(:call).and_return(result)

    post orders_path, params: {
      order: {
        order_number: "ORD-REQ-CREATE-3", customer_id: customers(:cus_one).id,
        used_points: 0, recipient_name: "テスト太郎",
        recipient_address: "東京都千代田区1-1-1", delivery_date: (Date.current + 7).iso8601,
        carrier: "yamato", payment_method: "credit_card",
        lines: [ { product_variant_id: variant.id, quantity: 1 } ]
      }
    }

    expect(response).to redirect_to(orders_path)
    expect(Order.find_by(order_number: "ORD-REQ-CREATE-3")).to be_present
    follow_redirect!
    expect(response.body).to include("カード登録を開始できませんでした")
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

    it "accepts a signed charge success event without login and records the receipt" do
      variant = create_product(code: "REQ-WH-1", price: 1000, tax_rate: 10)
      order = create_order_with_line(order_number: "ORD-REQ-WH-1", product: variant,
                                     quantity: 1, status: "shipped")
      payload = JSON.generate(
        type: "payment_intent.succeeded",
        data: { object: { id: "pi_test_req", amount: 1100, amount_received: 1100,
                          metadata: { order_number: order.order_number,
                                      purpose: "charge" } } }
      )

      signed_post(payload)

      expect(response).to have_http_status(:ok)
      order.reload
      expect(order.payment_status).to eq("paid")
      expect(order.order_payment.amount).to eq(1100)
    end

    it "rejects a bad signature" do
      payload = JSON.generate(type: "payment_intent.succeeded", data: { object: {} })

      signed_post(payload, secret: "whsec_wrong")

      expect(response).to have_http_status(:bad_request)
    end
  end
end
