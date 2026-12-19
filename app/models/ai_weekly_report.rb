# frozen_string_literal: true

# AI定期レポート。週次で集計した売上・在庫・問い合わせの数値を
# スナップショットとして持ち、Gemini が文章化した要約と一緒に保存する。
# 集計の正は AiAssistant::WeeklyReportMetrics、文章化は
# AiAssistant::WeeklyReportGenerator が担う。
# 監査ログには操作の事実だけを残し、要約本文と集計値は含めない。
class AiWeeklyReport < ApplicationRecord
  include AuditLoggable

  audit_excluded_attributes %i[summary metrics]

  validates :period_start, :period_end, :summary, :model, :generated_at, presence: true
  validates :period_start, uniqueness: { scope: :period_end }
  validate :period_end_not_before_period_start

  scope :recent, -> { order(period_start: :desc, id: :desc) }

  # 対象期間の表示名（画面・監査ログの対象ラベルで共用する）
  def period_label
    "#{period_start.strftime('%Y/%m/%d')}〜#{period_end.strftime('%Y/%m/%d')}"
  end

  private

  def period_end_not_before_period_start
    return if period_start.blank? || period_end.blank?
    return if period_end >= period_start

    errors.add(:period_end, "は対象期間の開始日以降でなければなりません")
  end
end
