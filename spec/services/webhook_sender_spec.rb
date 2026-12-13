# frozen_string_literal: true

require "rails_helper"

# 送信の組み立て（URL・本文・署名ヘッダー）と結果の写像を、
# HTTP クライアントをダブルにして検証する。
RSpec.describe WebhookSender do
  before do
    @webhook = Webhook.create!(name: "配送先", url: "https://example.com/hook",
                               events: %w[product.created])
    @delivery = @webhook.webhook_deliveries.create!(
      event: "product.created",
      payload: { "event" => "product.created", "data" => { "code" => "SKU-1" } },
      subject_label: "商品 SKU-1"
    )
    @http_client = instance_double(WebhookHttpClient)
  end

  def sender_responding(code)
    allow(@http_client).to receive(:post)
      .and_return(WebhookHttpClient::Response.new(code))
    described_class.new(http_client: @http_client)
  end

  it "posts the payload to the webhook URL" do
    sender_responding(200).call(@delivery)

    expect(@http_client).to have_received(:post) do |url:, body:, headers:|
      expect(url).to eq("https://example.com/hook")
      expect(JSON.parse(body)).to eq(@delivery.payload)
      expect(headers["Content-Type"]).to eq("application/json")
    end
  end

  it "signs the request with the webhook secret" do
    sender_responding(200).call(@delivery)

    expect(@http_client).to have_received(:post) do |url:, body:, headers:|
      expect(headers["X-Webhook-Event"]).to eq("product.created")
      expect(headers["X-Webhook-Delivery-Id"]).to eq(@delivery.id.to_s)
      expected = "sha256=#{OpenSSL::HMAC.hexdigest('SHA256', @webhook.secret, body)}"
      expect(headers["X-Webhook-Signature"]).to eq(expected)
    end
  end

  it "returns the code with no error for 2xx responses" do
    expect(sender_responding(200).call(@delivery)).to eq([ 200, nil ])
    expect(sender_responding(201).call(@delivery)).to eq([ 201, nil ])
  end

  it "returns an HTTP error for non-2xx responses" do
    expect(sender_responding(300).call(@delivery)).to eq([ 300, "HTTP 300" ])
    expect(sender_responding(500).call(@delivery)).to eq([ 500, "HTTP 500" ])
  end

  it "returns the exception as the error on network failure" do
    allow(@http_client).to receive(:post).and_raise(Errno::ECONNREFUSED)

    code, error = described_class.new(http_client: @http_client).call(@delivery)
    expect(code).to be_nil
    expect(error).to include("Errno::ECONNREFUSED")
  end
end
