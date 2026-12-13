# frozen_string_literal: true

# 顧客ごとのメール送信履歴。誰に・いつ・送れたかどうかを残す。
# 宛先メールアドレスは送信時点の値を写し、監査ログの変更前後の値には含めない。
class CustomerMailDelivery < ApplicationRecord
  include AuditLoggable
  include HasLabels

  audit_excluded_attributes %i[email error_message]

  has_label :status

  STATUSES = {
    "queued" => "送信待ち",
    "sent" => "送信済み",
    "failed" => "送信失敗"
  }.freeze

  belongs_to :customer_mail_campaign
  belongs_to :customer

  enum :status, { queued: "queued", sent: "sent", failed: "failed" }, validate: true

  validates :email, presence: true, format: { with: URI::MailTo::EMAIL_REGEXP }
  validates :customer_id, uniqueness: { scope: :customer_mail_campaign_id }

  def mark_sent!
    update!(status: "sent", sent_at: Time.current, error_message: nil)
  end

  def mark_failed!(error)
    update!(status: "failed", error_message: "#{error.class}: #{error.message}")
  end
end
