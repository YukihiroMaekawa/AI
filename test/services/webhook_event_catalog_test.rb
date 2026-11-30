# frozen_string_literal: true

require "test_helper"

class WebhookEventCatalogTest < ActiveSupport::TestCase
  test "label_for returns the catalog label for a known event" do
    assert_equal "商品を作成", WebhookEventCatalog.label_for("product.created")
  end

  test "label_for returns the name itself for an unknown event" do
    assert_equal "unknown.event", WebhookEventCatalog.label_for("unknown.event")
  end

  test "names includes all catalog events" do
    assert_equal WebhookEventCatalog.all.map(&:name), WebhookEventCatalog.names
    assert_includes WebhookEventCatalog.names, "shipment.completed"
  end
end
