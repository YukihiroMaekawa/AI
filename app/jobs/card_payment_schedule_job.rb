# frozen_string_literal: true

# カード決済バッチの自動実行の入口。GoodJob の cron で1時間ごとに起動し
# （設定は config/application.rb の config.good_job.cron）、
# 全て出庫された未決済のクレジットカード注文があれば BatchRun を
# 作ってワーカへ渡す。キーが未設定・対象が無いときは何もしない
# （空のバッチ履歴を量産しない）。
class CardPaymentScheduleJob < ApplicationJob
  queue_as :default

  def perform
    return unless Payments::StripeClient.enabled?

    total_count = Order.card_charge_targets.count
    return if total_count.zero?

    AuditContext.set(channel: "batch", feature: "orders", action: "execute") do
      BatchStarter.call(
        kind: "card_payment_charge",
        job: CardPaymentBatchJob,
        total_count: total_count,
        input: { trigger: "auto" }
      )
    end
  end
end
