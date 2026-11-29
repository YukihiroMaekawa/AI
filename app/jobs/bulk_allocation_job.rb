# frozen_string_literal: true

# 一括引当のワーカ処理。対象注文を1件ずつ引当し、結果をバッチ履歴に残す。
class BulkAllocationJob < ApplicationJob
  queue_as :default

  private

  def run_batch(batch)
    ids = Array(batch.input["order_ids"]).map(&:to_i)
    # 倉庫未指定の旧バッチは先頭の倉庫を既定とする
    warehouse = Warehouse.find_by(id: batch.input["warehouse_id"]) || Warehouse.ordered.first
    targets = Order.where(id: ids).pending.order(:delivery_date, :id)
    details, success, failure = collect_results(
      targets,
      rescue_classes: [ OrderAllocator::InsufficientStock, OrderAllocator::InvalidStatus,
                        OrderAllocator::WarehouseRequired ],
      label: ->(order) { order.order_number }
    ) do |order|
      OrderAllocator.new(order, warehouse: warehouse).allocate!
      nil
    end
    # 対象から外れた（既に引当済みなど）注文は失敗として記録する
    processed = details.map { |d| d["label"] }
    Order.where(id: ids).where.not(order_number: processed).find_each do |order|
      failure += 1
      details << { "label" => order.order_number, "ok" => false, "reason" => "未出荷ではないため対象外でした" }
    end

    batch.finish!(success_count: success, failure_count: failure, details: details)
  end
end
