# frozen_string_literal: true

# ポイント失効前通知ジョブ。GoodJob の cron で1日1回起動し、有効期限の
# 30日前・7日前のポイントロットを持つ顧客へメールで知らせる
# （設定は config/application.rb の config.good_job.cron）。
# 実行自体も監査ログに残す（経路=バッチ）。
class PointExpiryNoticeJob < ApplicationJob
  queue_as :default

  # 通知サービスの差し替え口（テストで委譲を検証するため）
  class_attribute :notifier_class, default: Customers::PointExpiryNotifier

  def perform
    AuditContext.set(channel: "batch", feature: "customers",
                     action: "notify_point_expiry") do
      result = self.class.notifier_class.call
      AuditLog.record!(
        channel: "batch", feature: "customers", action: "notify_point_expiry",
        subject_label: "ポイント失効前通知",
        details: {
          "sent" => result[:sent],
          "failed" => result[:failed],
          "skipped" => result[:skipped]
        }
      )
    end
  end
end
