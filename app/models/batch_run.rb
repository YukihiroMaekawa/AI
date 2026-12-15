# frozen_string_literal: true

# バッチ処理の履歴・ステータス管理。
# 一括引当・CSV取り込みなどの一括処理は必ずこのレコードを作ってから
# ワーカー（GoodJob）で実行し、進捗と結果をここに残す。
class BatchRun < ApplicationRecord
  include AuditLoggable
  include HasLabels

  # payload はCSV本文全体（配送先氏名・住所・電話を含む）、details/input/
  # error_message も個人情報や入力内容を含み得るため、監査ログへ複製しない。
  # 詳細はバッチ管理画面（このレコード自体）が正。
  audit_excluded_attributes %i[payload details input error_message]

  has_label :kind
  has_label :status

  KINDS = {
    "bulk_allocation" => "一括引当",
    "csv_import" => "注文CSV取り込み",
    "inbound_csv_import" => "入庫予定CSV取り込み",
    "box_packing" => "一括箱割り",
    "slip_export" => "伝票出力",
    "bulk_shipping" => "一括出庫",
    "shortage_simulation" => "欠品シミュレーション",
    "customer_mail" => "顧客メール通知"
  }.freeze

  STATUSES = {
    "queued" => "待機中",
    "processing" => "処理中",
    "completed" => "完了",
    "failed" => "失敗"
  }.freeze

  # 実行中（待機中・処理中）のステータス集合の正
  RUNNING_STATUSES = %w[queued processing].freeze

  validates :kind, presence: true, inclusion: { in: KINDS.keys }
  validates :status, presence: true, inclusion: { in: STATUSES.keys }

  scope :recent, -> { order(created_at: :desc) }
  scope :running, -> { where(status: RUNNING_STATUSES) }

  def running?
    RUNNING_STATUSES.include?(status)
  end

  def duration_seconds
    return nil unless started_at && finished_at
    (finished_at - started_at).round(1)
  end

  def start!
    update!(status: "processing", started_at: Time.current)
  end

  # details: [{ "label" => ..., "ok" => true/false, "reason" => ... }, ...]
  def finish!(success_count:, failure_count:, details:)
    update!(
      status: "completed",
      success_count: success_count,
      failure_count: failure_count,
      details: details,
      finished_at: Time.current
    )
  end

  def fail!(error)
    update!(
      status: "failed",
      error_message: "#{error.class}: #{error.message}",
      finished_at: Time.current
    )
  end
end
