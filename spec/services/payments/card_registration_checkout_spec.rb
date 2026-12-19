# frozen_string_literal: true

require "rails_helper"

RSpec.describe Payments::CardRegistrationCheckout do
  def build_order(order_number: "ORD-REG-1", **attrs)
    variant = create_product(code: "REG-#{order_number}", price: 1000, tax_rate: 10)
    create_order_with_line(order_number: order_number, product: variant, quantity: 1, **attrs)
  end

  def enabled_client
    instance_double(Payments::StripeClient, enabled?: true)
  end

  it "creates a setup session and records its id on the order" do
    order = build_order
    client = enabled_client
    allow(client).to receive(:create_setup_checkout_session)
      .and_return("id" => "cs_setup_1", "url" => "https://checkout.example/cs_setup_1")

    result = described_class.call(
      order: order, success_url: "https://example.com/ok",
      cancel_url: "https://example.com/ng", client: client
    )

    expect(result.success?).to be(true)
    expect(result.checkout_url).to eq("https://checkout.example/cs_setup_1")
    expect(order.reload.stripe_setup_session_id).to eq("cs_setup_1")
    expect(client).to have_received(:create_setup_checkout_session).with(
      order_number: order.order_number, success_url: "https://example.com/ok",
      cancel_url: "https://example.com/ng", customer_id: nil
    )
  end

  it "refuses when the key is not configured" do
    order = build_order
    client = instance_double(Payments::StripeClient, enabled?: false)

    result = described_class.call(
      order: order, success_url: "https://example.com/ok",
      cancel_url: "https://example.com/ng", client: client
    )

    expect(result.success?).to be(false)
    expect(result.message).to include("STRIPE_SECRET_KEY")
    expect(order.reload.stripe_setup_session_id).to be_nil
  end

  it "refuses non-credit-card and already registered orders" do
    client = enabled_client
    bank = build_order(order_number: "ORD-REG-2", payment_method: "bank_transfer")
    result = described_class.call(
      order: bank, success_url: "https://example.com/ok",
      cancel_url: "https://example.com/ng", client: client
    )
    expect(result.success?).to be(false)

    registered = build_order(order_number: "ORD-REG-3")
    registered.update!(stripe_customer_id: "cus_test", stripe_payment_method_id: "pm_test")
    result = described_class.call(
      order: registered, success_url: "https://example.com/ok",
      cancel_url: "https://example.com/ng", client: client
    )
    expect(result.success?).to be(false)
    expect(result.message).to include("登録済み")
  end

  it "returns the Stripe error message as a failure" do
    order = build_order
    client = enabled_client
    allow(client).to receive(:create_setup_checkout_session)
      .and_raise(Payments::StripeClient::Error.new(:api_error, "Stripe API でエラー"))

    result = described_class.call(
      order: order, success_url: "https://example.com/ok",
      cancel_url: "https://example.com/ng", client: client
    )

    expect(result.success?).to be(false)
    expect(result.message).to eq("Stripe API でエラー")
  end
end

RSpec.describe Payments::CardRegistrationCheckout, "malformed response" do
  it "fails when the session response lacks id or url" do
    variant = create_product(code: "REGY-1", price: 1000, tax_rate: 10)
    order = create_order_with_line(order_number: "ORD-REGY-1", product: variant, quantity: 1)
    client = instance_double(Payments::StripeClient, enabled?: true)
    allow(client).to receive(:create_setup_checkout_session).and_return({})

    result = described_class.call(
      order: order, success_url: "https://example.com/ok",
      cancel_url: "https://example.com/ng", client: client
    )

    expect(result.success?).to be(false)
    expect(result.message).to include("読み取れません")
  end
end
