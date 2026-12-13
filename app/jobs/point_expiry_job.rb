# frozen_string_literal: true

# ポイント失効ジョブ。GoodJob の cron で1日1回起動し、有効期限を
# 過ぎたポイントロットを失効させる（設定は config/application.rb の
# config.good_job.cron）。実行自体も監査ログに残す（経路=バッチ）。
class PointExpiryJob < ApplicationJob
  queue_as :default

  # 失効サービスの差し替え口（テストで委譲を検証するため）
  class_attribute :expirer_class, default: Customers::PointExpirer

  def perform
    AuditContext.set(channel: "batch", feature: "customers", action: "expire_points") do
      result = self.class.expirer_class.call
      AuditLog.record!(
        channel: "batch", feature: "customers", action: "expire_points",
        subject_label: "ポイント失効",
        details: {
          "expired_customers" => result[:customers],
          "expired_points" => result[:points]
        }
      )
    end
  end
end
