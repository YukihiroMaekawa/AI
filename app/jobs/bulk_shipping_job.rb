# frozen_string_literal: true

# 一括出庫ジョブ。対象の箱を1箱ずつ出庫し、結果をバッチ履歴に残す。
# 箱は互いに独立しているため、1箱の失敗（未検品・在庫不足など）では
# 止めず、その箱だけ失敗として理由を記録して処理を続ける。
class BulkShippingJob < ApplicationJob
  queue_as :default

  # 出庫サービスの差し替え口（テストで委譲を検証するため）
  class_attribute :shipper_class, default: Shipping::BoxShipper

  private

  def run_batch(batch)
    ids = Array(batch.input["box_ids"]).map(&:to_i)
    targets = ShipmentBox.where(id: ids).packed
              .joins(:order).order("orders.delivery_date", :id)
    # 対象外として失敗に記録する箱も含め、実在する箱数が対象件数
    record_total_count(batch, ShipmentBox.where(id: ids).count)
    details, success, failure = collect_results(
      targets,
      rescue_classes: [ Shipping::BoxShipper::Error ],
      label: ->(box) { box.slip_number }
    ) do |box|
      self.class.shipper_class.new(box).call
      nil
    end
    # 対象から外れた（実行前に個別出庫などで出庫済みになった）箱も失敗として記録する
    failure += record_out_of_scope(
      ShipmentBox.where(id: ids), details,
      label: ->(box) { box.slip_number },
      reason: "出庫済みのため対象外でした"
    )

    batch.finish!(success_count: success, failure_count: failure, details: details)
  end
end
