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
    # 一括箱割り1回の実行 = 箱割り番号1つ。対象注文全部の箱に同じ run を付ける
    run = PackingRun.create!
    Order.where(id: ids).allocated.order(:delivery_date, :id).each do |order|
      begin
        BoxPacker.new(order).pack!(packing_run: run)
        details << { "label" => order.order_number, "ok" => true,
                     "reason" => "#{order.shipment_boxes.count}箱に分割" }
        success += 1
      rescue BoxPacker::InvalidStatus => e
        details << { "label" => order.order_number, "ok" => false, "reason" => e.message }
        failure += 1
      end
    end
    # 箱が1つもできなかった run は番号だけ残らないよう削除する
    run.destroy! if run.shipment_boxes.empty?
    batch.finish!(success_count: success, failure_count: failure, details: details)
  rescue => e
    batch&.fail!(e)
    raise
  end
end
