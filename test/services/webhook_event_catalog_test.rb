# frozen_string_literal: true

require "test_helper"

class WebhookEventCatalogTest < ActiveSupport::TestCase
  test "label_for returns the catalog label for a known event" do
    assert_equal "商品を作成", WebhookEventCatalog.label_for("product.created")
  end

  test "label_for returns the name itself for an unknown event" do
    assert_equal "unknown.event", WebhookEventCatalog.label_for("unknown.event")
  end

  # 仕様書（docs/specs/warehouse-system/webhooks.md）に定めた26イベントが
  # 欠けても増えてもいけないことを、具体的な一覧で固定する。
  # カタログ自身から期待値を組み立てると、イベントを削除しても両辺が一緒に
  # 縮んで検出できないため、期待値はリテラルで持つ。
  test "names returns exactly the events defined in the spec" do
    expected = %w[
      product.created product.updated product.deleted
      warehouse.created warehouse.updated warehouse.deleted
      location.created location.updated location.deleted
      shelf.created shelf.updated shelf.deleted
      order.created order.updated order.deleted order.cancelled
      stock.created stock.updated stock.deleted
      allocation.created allocation.released
      packing.completed packing.released
      slip_export.completed inspection.completed shipment.completed
    ]
    assert_equal expected, WebhookEventCatalog.names
  end
end
