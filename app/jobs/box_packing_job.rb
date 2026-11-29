# frozen_string_literal: true

# 一括箱割りジョブ。対象注文を1件ずつ箱割りし、結果をバッチ履歴に残す。
class BoxPackingJob < ApplicationJob
  queue_as :default

  def perform(batch_run_id)
    batch = BatchRun.find(batch_run_id)
    batch.start!

    details = []
    success = 0
    failure = 0
    ids = Array(batch.input["order_ids"]).map(&:to_i)
    Order.where(id: ids).allocated.order(:delivery_date, :id).each do |order|
      begin
        BoxPacker.new(order).pack!
        details << { "label" => order.order_number, "ok" => true,
                     "reason" => "#{order.shipment_boxes.count}箱に分割" }
        success += 1
      rescue BoxPacker::InvalidStatus => e
        details << { "label" => order.order_number, "ok" => false, "reason" => e.message }
        failure += 1
      end
    end
    batch.finish!(success_count: success, failure_count: failure, details: details)
  rescue => e
    batch&.fail!(e)
    raise
  end
end
