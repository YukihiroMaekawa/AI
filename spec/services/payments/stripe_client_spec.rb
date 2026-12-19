# frozen_string_literal: true

require "rails_helper"

RSpec.describe Payments::StripeClient do
  def stub_http(code:, body:)
    response = instance_double(Net::HTTPResponse, code: code.to_s, body: body)
    http = instance_double(Net::HTTP)
    allow(http).to receive(:use_ssl=)
    allow(http).to receive(:open_timeout=)
    allow(http).to receive(:read_timeout=)
    allow(http).to receive(:write_timeout=)
    allow(http).to receive(:request).and_return(response)
    allow(Net::HTTP).to receive(:new).and_return(http)
    http
  end

  def client
    described_class.new(secret_key: "sk_test_dummy")
  end

  it "is disabled without a secret key and refuses to call" do
    disabled = described_class.new(secret_key: nil)

    expect(disabled.enabled?).to be(false)
    expect {
      disabled.create_setup_checkout_session(
        order_number: "ORD-1", success_url: "https://example.com/ok",
        cancel_url: "https://example.com/ng"
      )
    }.to raise_error(Payments::StripeClient::Error) { |error|
      expect(error.kind).to eq(:not_configured)
    }
  end

  it "posts a setup checkout session and returns parsed JSON" do
    http = stub_http(code: 200, body: JSON.generate(id: "cs_setup_1", url: "https://checkout.example/cs_setup_1"))

    result = client.create_setup_checkout_session(
      order_number: "ORD-1", success_url: "https://example.com/ok",
      cancel_url: "https://example.com/ng"
    )

    expect(result).to eq("id" => "cs_setup_1", "url" => "https://checkout.example/cs_setup_1")
    expect(http).to have_received(:request) do |request|
      expect(request.uri.to_s).to eq("https://api.stripe.com/v1/checkout/sessions")
      form = URI.decode_www_form(request.body).to_h
      expect(form["mode"]).to eq("setup")
      expect(form["payment_method_types[0]"]).to eq("card")
      expect(form["metadata[order_number]"]).to eq("ORD-1")
      expect(form["success_url"]).to eq("https://example.com/ok")
    end
  end

  it "retrieves a checkout session with the setup intent expanded" do
    http = stub_http(code: 200, body: JSON.generate(id: "cs_setup_1", mode: "setup"))

    result = client.retrieve_checkout_session("cs_setup_1")

    expect(result["mode"]).to eq("setup")
    expect(http).to have_received(:request) do |request|
      expect(request.uri.to_s)
        .to eq("https://api.stripe.com/v1/checkout/sessions/cs_setup_1?expand%5B0%5D=setup_intent")
    end
  end

  it "creates a manual-capture payment intent for the 1 yen authorization" do
    http = stub_http(code: 200, body: JSON.generate(id: "pi_auth_1", status: "requires_capture"))

    client.create_payment_intent(
      amount: 1, customer_id: "cus_test", payment_method_id: "pm_test",
      order_number: "ORD-1", purpose: "authorization",
      capture_method: "manual", off_session: true
    )

    expect(http).to have_received(:request) do |request|
      expect(request.uri.to_s).to eq("https://api.stripe.com/v1/payment_intents")
      form = URI.decode_www_form(request.body).to_h
      expect(form["amount"]).to eq("1")
      expect(form["currency"]).to eq("jpy")
      expect(form["capture_method"]).to eq("manual")
      expect(form["off_session"]).to eq("true")
      expect(form["metadata[purpose]"]).to eq("authorization")
    end
  end

  it "cancels a payment intent" do
    http = stub_http(code: 200, body: JSON.generate(id: "pi_auth_1", status: "canceled"))

    client.cancel_payment_intent("pi_auth_1")

    expect(http).to have_received(:request) do |request|
      expect(request.uri.to_s)
        .to eq("https://api.stripe.com/v1/payment_intents/pi_auth_1/cancel")
    end
  end

  it "maps a card decline to a card_declined error with the payment intent id" do
    stub_http(code: 402, body: JSON.generate(
                error: { message: "Your card was declined.",
                         payment_intent: { id: "pi_ng" } }
              ))

    expect {
      client.create_payment_intent(
        amount: 1100, customer_id: "cus_test", payment_method_id: "pm_test",
        order_number: "ORD-1", purpose: "charge", off_session: true
      )
    }.to raise_error(Payments::StripeClient::Error) { |error|
      expect(error.kind).to eq(:card_declined)
      expect(error.payment_intent_id).to eq("pi_ng")
    }
  end

  it "maps an authentication error to an invalid request error" do
    stub_http(code: 401, body: JSON.generate(error: { message: "Invalid API Key" }))

    expect {
      client.create_setup_checkout_session(
        order_number: "ORD-1", success_url: "https://example.com/ok",
        cancel_url: "https://example.com/ng"
      )
    }.to raise_error(Payments::StripeClient::Error) { |error|
      expect(error.kind).to eq(:invalid_request)
      expect(error.message).to include("STRIPE_SECRET_KEY")
    }
  end

  it "maps a non-JSON response to an api error" do
    stub_http(code: 502, body: "<html>bad gateway</html>")

    expect {
      client.create_setup_checkout_session(
        order_number: "ORD-1", success_url: "https://example.com/ok",
        cancel_url: "https://example.com/ng"
      )
    }.to raise_error(Payments::StripeClient::Error) { |error|
      expect(error.kind).to eq(:api_error)
    }
  end
end
