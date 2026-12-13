# frozen_string_literal: true

# Webhook のイベント一覧（SSoT）。
# 管理画面のチェックボックス、Webhook モデルの検証、発火側のイベント名は
# すべてここを参照する。イベント名は「対象.操作」のドット形式。
class Webhooks::EventCatalog
  Event = Struct.new(:name, :category, :label, keyword_init: true)

  EVENTS = [
    # マスター系 CRUD
    Event.new(name: "product.created", category: "商品マスター", label: "商品を作成"),
    Event.new(name: "product.updated", category: "商品マスター", label: "商品を更新"),
    Event.new(name: "product.deleted", category: "商品マスター", label: "商品を削除"),
    Event.new(name: "warehouse.created", category: "倉庫マスター", label: "倉庫を作成"),
    Event.new(name: "warehouse.updated", category: "倉庫マスター", label: "倉庫を更新"),
    Event.new(name: "warehouse.deleted", category: "倉庫マスター", label: "倉庫を削除"),
    Event.new(name: "location.created", category: "ロケーションマスター", label: "ロケーションを作成"),
    Event.new(name: "location.updated", category: "ロケーションマスター", label: "ロケーションを更新"),
    Event.new(name: "location.deleted", category: "ロケーションマスター", label: "ロケーションを削除"),
    Event.new(name: "shelf.created", category: "棚マスター", label: "棚を作成"),
    Event.new(name: "shelf.updated", category: "棚マスター", label: "棚を更新"),
    Event.new(name: "shelf.deleted", category: "棚マスター", label: "棚を削除"),
    Event.new(name: "supplier.created", category: "仕入先マスター", label: "仕入先を作成"),
    Event.new(name: "supplier.updated", category: "仕入先マスター", label: "仕入先を更新"),
    Event.new(name: "supplier.deleted", category: "仕入先マスター", label: "仕入先を削除"),
    Event.new(name: "customer.created", category: "顧客マスター", label: "顧客を作成"),
    Event.new(name: "customer.updated", category: "顧客マスター", label: "顧客を更新"),
    Event.new(name: "customer.deleted", category: "顧客マスター", label: "顧客を削除"),
    Event.new(name: "coupon.created", category: "クーポン", label: "クーポンを発行"),
    Event.new(name: "coupon.updated", category: "クーポン", label: "クーポンを更新"),
    Event.new(name: "coupon.deleted", category: "クーポン", label: "クーポンを削除"),
    # 注文・在庫の CRUD（注文の削除は物理削除とキャンセルを区別する）
    Event.new(name: "order.created", category: "注文", label: "注文を登録"),
    Event.new(name: "order.updated", category: "注文", label: "注文を更新"),
    Event.new(name: "order.deleted", category: "注文", label: "注文を削除（物理削除）"),
    Event.new(name: "order.cancelled", category: "注文", label: "注文をキャンセル"),
    Event.new(name: "stock.created", category: "在庫", label: "在庫を登録"),
    Event.new(name: "stock.updated", category: "在庫", label: "在庫を更新"),
    Event.new(name: "stock.deleted", category: "在庫", label: "在庫を削除"),
    # 入庫予定の CRUD（入庫確定・入庫取消は業務処理側のイベントで通知する）
    Event.new(name: "inbound_schedule.created", category: "入庫予定", label: "入庫予定を登録"),
    Event.new(name: "inbound_schedule.updated", category: "入庫予定", label: "入庫予定を更新"),
    Event.new(name: "inbound_schedule.deleted", category: "入庫予定", label: "入庫予定を削除"),
    # 業務処理
    Event.new(name: "allocation.created", category: "業務処理", label: "在庫引当"),
    Event.new(name: "allocation.released", category: "業務処理", label: "引当取消"),
    Event.new(name: "packing.completed", category: "業務処理", label: "箱割り"),
    Event.new(name: "packing.released", category: "業務処理", label: "箱割り取消"),
    Event.new(name: "slip_export.completed", category: "業務処理", label: "伝票出力"),
    Event.new(name: "inspection.completed", category: "業務処理", label: "検品"),
    Event.new(name: "shipment.completed", category: "業務処理", label: "出庫"),
    Event.new(name: "inbound_schedule.received", category: "業務処理", label: "入庫確定"),
    Event.new(name: "inbound_schedule.receiving_cancelled", category: "業務処理", label: "入庫取消"),
    Event.new(name: "return.created", category: "業務処理", label: "返品登録"),
    Event.new(name: "return.cancelled", category: "業務処理", label: "返品取消"),
    Event.new(name: "return.restocked", category: "業務処理", label: "返品の在庫戻し"),
    Event.new(name: "sale.recorded", category: "業務処理", label: "売上計上"),
    Event.new(name: "point.expired", category: "業務処理", label: "ポイント失効"),
    Event.new(name: "coupon.used", category: "業務処理", label: "クーポン利用")
  ].freeze

  def self.names
    EVENTS.map(&:name)
  end

  def self.label_for(name)
    EVENTS.find { |event| event.name == name }&.label || name
  end

  # 管理画面のチェックボックス用にカテゴリでグループ化した配列。
  # [{ category:, events: [{ name:, label: }] }]
  def self.grouped
    EVENTS.group_by(&:category).map do |category, events|
      {
        category: category,
        events: events.map { |event| { name: event.name, label: event.label } }
      }
    end
  end
end
