# frozen_string_literal: true

# 孤児 blob 掃除ジョブ。GoodJob の cron で1日1回起動する
# （設定は config/application.rb の config.good_job.cron）。
# 実行自体も監査ログに残す（経路=バッチ）。
class OrphanBlobCleanupJob < ApplicationJob
  queue_as :default

  # 掃除サービスの差し替え口（テストで委譲を検証するため）
  class_attribute :cleaner_class, default: OrphanBlobCleaner

  def perform
    AuditContext.set(channel: "batch", feature: "products", action: "cleanup_orphan_blobs") do
      deleted_count = self.class.cleaner_class.call
      AuditLog.record!(
        channel: "batch", feature: "products", action: "cleanup_orphan_blobs",
        subject_label: "孤児画像ファイルの掃除",
        details: { "deleted_blob_count" => deleted_count }
      )
    end
  end
end
