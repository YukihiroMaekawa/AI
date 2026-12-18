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

  it "is disabled without a secret key and refuses to call" do
    client = described_class.new(secret_key: nil)

    expect(client.enabled?).to be(false)
    expect {
      client.create_checkout_session(amount: 1100, order_number: "ORD-1",
                                     success_url: "https://example.com/ok",
                                     cancel_url: "https://example.com/ng")
    }.to raise_error(Payments::StripeClient::Error) { |error|
      expect(error.kind).to eq(:not_configured)
    }
  end

  it "posts a checkout session with the amount in yen and returns parsed JSON" do
    http = stub_http(code: 200, body: JSON.generate(id: "cs_test_1", url: "https://checkout.example/cs_test_1"))

    result = described_class.new(secret_key: "sk_test_dummy").create_checkout_session(
      amount: 1100, order_number: "ORD-1",
      success_url: "https://example.com/ok", cancel_url: "https://example.com/ng"
    )

    expect(result).to eq("id" => "cs_test_1", "url" => "https://checkout.example/cs_test_1")
    expect(http).to have_received(:request) do |request|
      expect(request.uri.to_s).to eq("https://api.stripe.com/v1/checkout/sessions")
      form = URI.decode_www_form(request.body).to_h
      expect(form["mode"]).to eq("payment")
      expect(form["line_items[0][price_data][currency]"]).to eq("jpy")
      expect(form["line_items[0][price_data][unit_amount]"]).to eq("1100")
      expect(form["metadata[order_number]"]).to eq("ORD-1")
      expect(form["success_url"]).to eq("https://example.com/ok")
    end
  end

  it "maps an authentication error to an invalid request error" do
    stub_http(code: 401, body: JSON.generate(error: { message: "Invalid API Key" }))

    expect {
      described_class.new(secret_key: "sk_test_dummy").create_checkout_session(
        amount: 1100, order_number: "ORD-1",
        success_url: "https://example.com/ok", cancel_url: "https://example.com/ng"
      )
    }.to raise_error(Payments::StripeClient::Error) { |error|
      expect(error.kind).to eq(:invalid_request)
      expect(error.message).to include("STRIPE_SECRET_KEY")
    }
  end

  it "maps a non-JSON response to an api error" do
    stub_http(code: 502, body: "<html>bad gateway</html>")

    expect {
      described_class.new(secret_key: "sk_test_dummy").create_checkout_session(
        amount: 1100, order_number: "ORD-1",
        success_url: "https://example.com/ok", cancel_url: "https://example.com/ng"
      )
    }.to raise_error(Payments::StripeClient::Error) { |error|
      expect(error.kind).to eq(:api_error)
    }
  end
end
