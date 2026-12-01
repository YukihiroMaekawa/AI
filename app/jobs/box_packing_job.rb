# frozen_string_literal: true

# 一括箱割りジョブ。対象注文を1件ずつ箱割りし、結果をバッチ履歴に残す。
class BoxPackingJob < ApplicationJob
  queue_as :default

  private

  def run_batch(batch)
    ids = Array(batch.input["order_ids"]).map(&:to_i)
    # 一括箱割り1回の実行 = 箱割り番号1つ。対象注文全部の箱に同じ run を付ける
    run = PackingRun.create!
    begin
      targets = Order.where(id: ids).allocated.order(:delivery_date, :id)
      details, success, failure = collect_results(
        targets,
        rescue_classes: [ BoxPacker::InvalidStatus ],
        label: ->(order) { order.order_number }
      ) do |order|
        BoxPacker.new(order).pack!(packing_run: run)
        "#{order.shipment_boxes.count}箱に分割"
      end
      batch.finish!(success_count: success, failure_count: failure, details: details)
    ensure
      # 箱が1つもできなかった run は番号だけ残らないよう削除する。
      # 正常終了時だけでなく、想定外の例外でジョブが落ちた場合も掃除する
      run.destroy! if run.shipment_boxes.empty?
    end
  end
end
