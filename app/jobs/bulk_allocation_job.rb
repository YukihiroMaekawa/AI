# frozen_string_literal: true

# 一括引当のワーカ処理。対象注文を1件ずつ引当し、結果をバッチ履歴に残す。
class BulkAllocationJob < ApplicationJob
  queue_as :default

  def perform(batch_run_id)
    batch = BatchRun.find(batch_run_id)
    batch.start!

    details = []
    success = 0
    failure = 0
    ids = Array(batch.input["order_ids"]).map(&:to_i)
    # 倉庫未指定の旧バッチは先頭の倉庫を既定とする
    warehouse = Warehouse.find_by(id: batch.input["warehouse_id"]) || Warehouse.ordered.first
    Order.where(id: ids).in_status("pending").order(:delivery_date, :id).each do |order|
      begin
        OrderAllocator.new(order, warehouse: warehouse).allocate!
        success += 1
        details << { "label" => order.order_number, "ok" => true, "reason" => nil }
      rescue OrderAllocator::InsufficientStock, OrderAllocator::InvalidStatus,
             OrderAllocator::WarehouseRequired => e
        failure += 1
        details << { "label" => order.order_number, "ok" => false, "reason" => e.message }
      end
    end
    # 対象から外れた（既に引当済みなど）注文は失敗として記録する
    processed = details.map { |d| d["label"] }
    Order.where(id: ids).where.not(order_number: processed).find_each do |order|
      failure += 1
      details << { "label" => order.order_number, "ok" => false, "reason" => "未出荷ではないため対象外でした" }
    end

    batch.finish!(success_count: success, failure_count: failure, details: details)
  rescue => e
    batch&.fail!(e)
    raise
  end
end
