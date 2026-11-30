# frozen_string_literal: true

require "test_helper"

class WebhookTest < ActiveSupport::TestCase
  def valid_attributes
    { name: "連携先A", url: "https://example.com/hook", events: %w[product.created] }
  end

  test "valid webhook can be saved and secret is auto-generated" do
    webhook = Webhook.new(valid_attributes)
    assert webhook.valid?
    assert webhook.save
    assert webhook.secret.present?
    assert_equal 64, webhook.secret.length
  end

  test "name and url are required and url must start with http" do
    assert_not Webhook.new(valid_attributes.merge(name: "")).valid?
    assert_not Webhook.new(valid_attributes.merge(url: "")).valid?
    assert_not Webhook.new(valid_attributes.merge(url: "example.com/hook")).valid?
    assert Webhook.new(valid_attributes.merge(url: "http://example.com/hook")).valid?
  end

  test "unknown events are rejected" do
    webhook = Webhook.new(valid_attributes.merge(events: %w[product.created unknown.event]))
    assert_not webhook.valid?
    assert webhook.errors[:events].present?
  end

  test "all catalog events are accepted" do
    assert Webhook.new(valid_attributes.merge(events: WebhookEventCatalog.names)).valid?
  end

  test "subscribed_to? and scopes filter by event and enabled" do
    subscribed = Webhook.create!(valid_attributes)
    other = Webhook.create!(valid_attributes.merge(name: "連携先B", events: %w[order.created]))
    disabled = Webhook.create!(valid_attributes.merge(name: "連携先C", enabled: false))

    assert subscribed.subscribed_to?("product.created")
    assert_not subscribed.subscribed_to?("order.created")
    assert_equal [ subscribed ], Webhook.enabled.subscribed_to("product.created").to_a
    assert_equal [ other ], Webhook.enabled.subscribed_to("order.created").to_a
    assert_not_includes Webhook.enabled, disabled
  end

  test "regenerate_secret! replaces the secret" do
    webhook = Webhook.create!(valid_attributes)
    old_secret = webhook.secret
    webhook.regenerate_secret!
    assert webhook.secret.present?
    assert_not_equal old_secret, webhook.secret
  end

  test "destroying a webhook destroys its deliveries" do
    webhook = Webhook.create!(valid_attributes)
    webhook.webhook_deliveries.create!(event: "product.created", payload: { "event" => "product.created" })
    assert_difference "WebhookDelivery.count", -1 do
      webhook.destroy!
    end
  end
end
