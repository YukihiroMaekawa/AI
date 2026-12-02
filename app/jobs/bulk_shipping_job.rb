# frozen_string_literal: true

# 一括出庫ジョブ。対象の箱を1箱ずつ出庫し、結果をバッチ履歴に残す。
# 箱は互いに独立しているため、1箱の失敗（未検品・在庫不足など）では
# 止めず、その箱だけ失敗として理由を記録して処理を続ける。
class BulkShippingJob < ApplicationJob
  queue_as :default

  private

  def run_batch(batch)
    ids = Array(batch.input["box_ids"]).map(&:to_i)
    targets = ShipmentBox.where(id: ids, status: "packed")
              .joins(:order).order("orders.delivery_date", :id)
    details, success, failure = collect_results(
      targets,
      rescue_classes: [ BoxShipper::Error ],
      label: ->(box) { box.slip_number }
    ) do |box|
      BoxShipper.new(box).ship!
      nil
    end
    failure += record_out_of_scope_boxes(ids, details)

    batch.finish!(success_count: success, failure_count: failure, details: details)
  end

  # 対象から外れた（実行前に個別出庫などで出庫済みになった）箱を
  # 失敗として details に追加し、その件数を返す
  def record_out_of_scope_boxes(ids, details)
    processed = details.map { |d| d["label"] }
    count = 0
    ShipmentBox.where(id: ids).where.not(slip_number: processed).find_each do |box|
      count += 1
      details << { "label" => box.slip_number, "ok" => false, "reason" => "出庫済みのため対象外でした" }
    end
    count
  end
end
