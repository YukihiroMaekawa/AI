# frozen_string_literal: true

# AI異常検知の説明。検知（件数の急増判定）は
# AiAssistant::AnomalyDetector、説明文の生成は
# AiAssistant::AnomalyExplainer が担い、ここは保存された説明を表す。
# 説明本文と集計JSONは監査ログの変更前後の値に含めない
# （AiMessage の本文と同じ扱い）。
class AiAnomalyExplanation < ApplicationRecord
  include AuditLoggable

  audit_excluded_attributes %i[explanation metrics]

  KINDS = {
    "payment_failures" => "決済失敗の急増",
    "shortage" => "欠品の急増",
    "returns" => "返品の急増",
    "inquiries" => "問い合わせの急増",
    "webhook_failures" => "Webhook送信失敗の急増",
    "batch_failures" => "バッチ失敗の急増",
    "stock_disposals" => "在庫廃棄の急増"
  }.freeze

  validates :kind, presence: true, inclusion: { in: KINDS.keys }
  validates :detected_on, presence: true, uniqueness: { scope: :kind }
  validates :title, :explanation, :model, :generated_at, presence: true

  def kind_label
    KINDS.fetch(kind, kind)
  end
end
