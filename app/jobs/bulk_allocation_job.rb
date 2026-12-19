# frozen_string_literal: true

# 一括引当のワーカ処理。対象注文を1件ずつ引当し、結果をバッチ履歴に残す。
class BulkAllocationJob < ApplicationJob
  queue_as :default

  # 引当サービスの差し替え口（テストで委譲を検証するため）
  class_attribute :allocator_class, default: Orders::OrderAllocator::Allocate

  private

  def run_batch(batch)
    ids = Array(batch.input["order_ids"]).map(&:to_i)
    # 倉庫未指定の旧バッチは先頭の倉庫を既定とする
    warehouse = Warehouse.find_by(id: batch.input["warehouse_id"]) || Warehouse.default
    targets = Order.where(id: ids).pending.in_delivery_order
    # 対象外として失敗に記録する注文も含め、実在する注文数が対象件数
    record_total_count(batch, Order.where(id: ids).count)
    details, success, failure = collect_results(
      targets,
      rescue_classes: [ Orders::OrderAllocator::InsufficientStock, Orders::OrderAllocator::InvalidStatus,
                        Orders::OrderAllocator::WarehouseRequired ],
      label: ->(order) { order.order_number }
    ) do |order|
      self.class.allocator_class.new(order, warehouse: warehouse).call
      nil
    end
    # 対象から外れた（既に引当済みなど）注文も失敗として記録する
    failure += record_out_of_scope(
      Order.where(id: ids), details,
      label: ->(order) { order.order_number },
      reason: "未出荷ではないため対象外でした"
    )

    batch.finish!(success_count: success, failure_count: failure, details: details)
  end
end
