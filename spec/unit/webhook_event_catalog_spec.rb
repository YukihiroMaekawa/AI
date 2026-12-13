# frozen_string_literal: true

require_relative "unit_helper"

RSpec.describe Webhooks::EventCatalog do
  it "label_for returns the catalog label for a known event" do
    expect(Webhooks::EventCatalog.label_for("product.created")).to eq("商品を作成")
  end

  it "label_for returns the name itself for an unknown event" do
    expect(Webhooks::EventCatalog.label_for("unknown.event")).to eq("unknown.event")
  end

  # 仕様書（docs/specs/warehouse-system/webhooks.md）に定めた46イベントが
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
      coupon.created coupon.updated coupon.deleted
      order.created order.updated order.deleted order.cancelled
      stock.created stock.updated stock.deleted
      inbound_schedule.created inbound_schedule.updated inbound_schedule.deleted
      allocation.created allocation.released
      packing.completed packing.released
      slip_export.completed inspection.completed shipment.completed
      inbound_schedule.received inbound_schedule.receiving_cancelled
      return.created return.cancelled return.restocked
      sale.recorded point.expired coupon.used
    ]
    expect(Webhooks::EventCatalog.names).to eq(expected)
  end

  it "grouped returns categories with name and label pairs for the admin checkboxes" do
    grouped = Webhooks::EventCatalog.grouped

    expect(grouped.map { |group| group[:category] }).to eq(
      %w[商品マスター 倉庫マスター ロケーションマスター 棚マスター 仕入先マスター 顧客マスター クーポン 注文 在庫 入庫予定 業務処理]
    )
    expect(grouped.first[:events]).to eq(
      [
        { name: "product.created", label: "商品を作成" },
        { name: "product.updated", label: "商品を更新" },
        { name: "product.deleted", label: "商品を削除" }
      ]
    )
    expect(grouped.sum { |group| group[:events].size }).to eq(Webhooks::EventCatalog::EVENTS.size)
  end
end
