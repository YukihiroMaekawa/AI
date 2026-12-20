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
    "product_csv_import" => "商品CSV取り込み",
    "box_packing" => "一括箱割り",
    "slip_export" => "伝票出力",
    "bulk_shipping" => "一括出庫",
    "shortage_simulation" => "欠品シミュレーション",
    "customer_mail" => "顧客メール通知",
    "card_payment_charge" => "クレジットカード決済",
    "payment_csv_import" => "入金CSV取り込み",
    "ticket_lottery" => "チケット抽選"
  }.freeze

  STATUSES = {
    "queued" => "待機中",
    "processing" => "処理中",
    "completed" => "完了",
    "failed" => "失敗"
  }.freeze

  validates :kind, presence: true, inclusion: { in: KINDS.keys }
  validates :status, presence: true, inclusion: { in: STATUSES.keys }
  # 対象件数は実行時に対象を取った時点で書くため、待機中は未確定（nil）
  validates :total_count, numericality: { only_integer: true, greater_than_or_equal_to: 0 },
                          allow_nil: true

  scope :recent, -> { order(created_at: :desc) }

  def running?
    %w[queued processing].include?(status)
  end

  def duration_seconds
    return nil unless started_at && finished_at
    (finished_at - started_at).round(1)
  end

  def start!
    update!(status: "processing", started_at: Time.current)
  end

  # 実行時に対象を取った時点で、正確な対象件数を書く
  def record_total_count!(count)
    update!(total_count: count)
  end

  # 対象件数の表示文言。未確定（待機中）は件数を出さない
  def total_count_label
    return "-" if total_count.nil?

    total_count.to_s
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
