# frozen_string_literal: true

require "rails_helper"

RSpec.describe WebhookEventCatalog do
  it "label_for returns the catalog label for a known event" do
    expect(WebhookEventCatalog.label_for("product.created")).to eq("商品を作成")
  end

  it "label_for returns the name itself for an unknown event" do
    expect(WebhookEventCatalog.label_for("unknown.event")).to eq("unknown.event")
  end

  # 仕様書（docs/specs/warehouse-system/webhooks.md）に定めた37イベントが
  # 欠けても増えてもいけないことを、具体的な一覧で固定する。
  # カタログ自身から期待値を組み立てると、イベントを削除しても両辺が一緒に
  # 縮んで検出できないため、期待値はリテラルで持つ。
  it "names returns exactly the events defined in the spec" do
    expected = %w[
      product.created product.updated product.deleted
      warehouse.created warehouse.updated warehouse.deleted
      location.created location.updated location.deleted
      shelf.created shelf.updated shelf.deleted
      supplier.created supplier.updated supplier.deleted
      customer.created customer.updated customer.deleted
      order.created order.updated order.deleted order.cancelled
      stock.created stock.updated stock.deleted
      inbound_schedule.created inbound_schedule.updated inbound_schedule.deleted
      allocation.created allocation.released
      packing.completed packing.released
      slip_export.completed inspection.completed shipment.completed
      inbound_schedule.received inbound_schedule.receiving_cancelled
    ]
    expect(WebhookEventCatalog.names).to eq(expected)
  end
end
