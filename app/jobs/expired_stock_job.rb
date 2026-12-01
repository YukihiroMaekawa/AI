# frozen_string_literal: true

# 期限切れ数の再計算ジョブ。GoodJob の cron で1日1回起動する
# （設定は config/application.rb の config.good_job.cron）。
# 実行自体も監査ログに残す（経路=バッチ）。
class ExpiredStockJob < ApplicationJob
  queue_as :default

  def perform
    AuditContext.set(channel: "batch", feature: "stocks", action: "refresh") do
      ExpiredStockRefresher.refresh!
      AuditLog.record!(
        channel: "batch", feature: "stocks", action: "refresh",
        subject_label: "期限切れ数の再計算",
        details: { "expired_stock_count" => Stock.where("expired_quantity > 0").count }
      )
    end
  end
end
