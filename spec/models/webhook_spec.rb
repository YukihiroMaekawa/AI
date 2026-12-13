# frozen_string_literal: true

require "rails_helper"

RSpec.describe Webhook do
  def valid_attributes
    { name: "連携先A", url: "https://example.com/hook", events: %w[product.created] }
  end

  it "valid webhook can be saved and secret is auto-generated" do
    webhook = Webhook.new(valid_attributes)
    expect(webhook.valid?).to be_truthy
    expect(webhook.save).to be_truthy
    expect(webhook.secret).to be_present
    expect(webhook.secret.length).to eq(64)
  end

  it "name and url are required and url must start with http" do
    expect(Webhook.new(valid_attributes.merge(name: "")).valid?).to be_falsey
    expect(Webhook.new(valid_attributes.merge(url: "")).valid?).to be_falsey
    expect(Webhook.new(valid_attributes.merge(url: "example.com/hook")).valid?).to be_falsey
    expect(Webhook.new(valid_attributes.merge(url: "http://example.com/hook")).valid?).to be_truthy
  end

  it "accepts legitimate url patterns (host, port, path, query, fragment, userinfo)" do
    %w[
      https://example.com
      https://example.com/hook
      http://example.com:8080/hook
      https://example.com:8443/hook?token=abc&x=1
      https://example.com/hook#fragment
      https://user:password@example.com/hook
    ].each do |url|
      expect(Webhook.new(valid_attributes.merge(url: url)).valid?).to be_truthy, "expected #{url} to be valid"
    end
  end

  it "rejects urls pointing at private addresses (SSRF protection)" do
    %w[
      http://localhost:3000/hook
      http://127.0.0.1/hook
      http://192.168.1.5/hook
      http://169.254.169.254/latest/meta-data
      http://2130706433/hook
    ].each do |url|
      webhook = Webhook.new(valid_attributes.merge(url: url))
      expect(webhook.valid?).to be_falsey, "expected #{url} to be invalid"
      expect(webhook.errors[:url]).to be_present
    end
  end

  it "allows private urls when WEBHOOK_ALLOW_PRIVATE_URLS is true (local development)" do
    allow(ENV).to receive(:[]).and_call_original
    allow(ENV).to receive(:[]).with("WEBHOOK_ALLOW_PRIVATE_URLS").and_return("true")

    expect(Webhook.new(valid_attributes.merge(url: "http://localhost:3000/hook")).valid?).to be_truthy
  end

  it "rejects urls with invalid suffixes" do
    [
      "https://example.com/hook\nhttps://evil.example.com/hook",
      "https://example.com/hook extra",
      "https://example.com/hook\n",
      "https://example.com/ho ok",
      "http://"
    ].each do |url|
      expect(Webhook.new(valid_attributes.merge(url: url)).valid?).to be_falsey, "expected #{url.inspect} to be invalid"
    end
  end

  it "unknown events are rejected" do
    webhook = Webhook.new(valid_attributes.merge(events: %w[product.created unknown.event]))
    expect(webhook.valid?).to be_falsey
    expect(webhook.errors[:events]).to be_present
  end

  it "all catalog events are accepted" do
    expect(Webhook.new(valid_attributes.merge(events: Webhooks::EventCatalog.names)).valid?).to be_truthy
  end

  it "subscribed_to? and scopes filter by event and enabled" do
    subscribed = Webhook.create!(valid_attributes)
    other = Webhook.create!(valid_attributes.merge(name: "連携先B", events: %w[order.created]))
    disabled = Webhook.create!(valid_attributes.merge(name: "連携先C", enabled: false))

    expect(subscribed.subscribed_to?("product.created")).to be_truthy
    expect(subscribed.subscribed_to?("order.created")).to be_falsey
    expect(Webhook.enabled.subscribed_to("product.created").to_a).to eq([ subscribed ])
    expect(Webhook.enabled.subscribed_to("order.created").to_a).to eq([ other ])
    expect(Webhook.enabled).not_to include(disabled)
  end

  it "regenerate_secret! replaces the secret" do
    webhook = Webhook.create!(valid_attributes)
    old_secret = webhook.secret
    webhook.regenerate_secret!
    expect(webhook.secret).to be_present
    expect(webhook.secret).not_to eq(old_secret)
  end

  it "destroying a webhook destroys its deliveries" do
    webhook = Webhook.create!(valid_attributes)
    webhook.webhook_deliveries.create!(event: "product.created", payload: { "event" => "product.created" })
    expect {
      webhook.destroy!
    }.to change { WebhookDelivery.count }.by(-1)
  end
end
