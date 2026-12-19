# frozen_string_literal: true

# カード決済バッチ。全て出庫されたクレジットカード注文を1件ずつ
# 登録済みカードで決済し、結果をバッチ履歴に残す。注文は互いに
# 独立しているため、1件の決済失敗では止めず、その注文だけ失敗として
# 理由を記録して処理を続ける。失敗した注文は再試行しない
# （対象抽出が決済失敗を除く）。
class CardPaymentBatchJob < ApplicationJob
  queue_as :default

  # 決済サービスの差し替え口（テストで委譲を検証するため）
  class_attribute :charger_class, default: Payments::CardCharge

  private

  def run_batch(batch)
    targets = Order.card_charge_targets
    record_total_count(batch, targets.count)
    details, success, failure = collect_results(
      targets,
      rescue_classes: [ BatchJob::ItemFailure ],
      label: ->(order) { order.order_number }
    ) do |order|
      result = self.class.charger_class.call(order: order)
      raise BatchJob::ItemFailure, result.message unless result.success?

      nil
    end

    batch.finish!(success_count: success, failure_count: failure, details: details)
  end
end
