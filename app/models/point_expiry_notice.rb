# frozen_string_literal: true

# ポイントロットの失効前通知の送信履歴。通知タイミング（有効期限の
# 何日前か）ごとにロットあたり1件だけ持ち、一意制約で同じロットへの
# 重複送信を防ぐ。宛先メールアドレスは送信時点の値を写し、監査ログの
# 変更前後の値には含めない。
class PointExpiryNotice < ApplicationRecord
  include AuditLoggable
  include HasLabels

  audit_excluded_attributes %i[email error_message]

  has_label :status

  STATUSES = {
    "queued" => "送信待ち",
    "sent" => "送信済み",
    "failed" => "送信失敗"
  }.freeze

  belongs_to :point_lot

  enum :status, { queued: "queued", sent: "sent", failed: "failed" }, validate: true

  validates :notice_days, numericality: { only_integer: true, greater_than: 0 }
  validates :email, presence: true, format: { with: URI::MailTo::EMAIL_REGEXP }
  validates :point_lot_id, uniqueness: { scope: :notice_days }

  def mark_sent!
    update!(status: "sent", sent_at: Time.current, error_message: nil)
  end

  def mark_failed!(error)
    update!(status: "failed", error_message: "#{error.class}: #{error.message}")
  end
end
