# frozen_string_literal: true

# AI定期レポートの自動生成。GoodJob の cron で毎週月曜午前8時に起動し
# （設定は config/application.rb の config.good_job.cron）、
# 前週（月曜〜日曜）の売上・在庫・問い合わせを集計して
# Gemini に文章化させ、AiWeeklyReport に保存する。
# APIキー未設定時は生成せず何もしない（fail-closed）。
# 同じ対象期間のレポートが既にあれば生成側が既存を返すため、
# cron の再実行でも二重に作らない。
class AiWeeklyReportJob < ApplicationJob
  queue_as :default

  # 生成サービスの差し替え口（テストで委譲を検証するため）
  class_attribute :generator_class, default: AiAssistant::WeeklyReportGenerator

  def perform
    return unless AiAssistant::GeminiClient.enabled?

    AuditContext.set(channel: "batch", feature: "ai_weekly_reports", action: "execute") do
      self.class.generator_class.call
    end
  end
end
