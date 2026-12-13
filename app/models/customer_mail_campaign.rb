# frozen_string_literal: true

# 顧客へのメール通知の配信単位。件名・本文と、宛先抽出に使った
# セグメント条件を保持する。実際の送信はバッチ（CustomerMailJob）で
# 顧客ごとに行い、結果は CustomerMailDelivery に残す。
# 監査ログには操作の事実だけを残し、件名・本文は変更前後の値に含めない。
class CustomerMailCampaign < ApplicationRecord
  include AuditLoggable

  audit_excluded_attributes %i[subject body segment_conditions]

  belongs_to :batch_run, optional: true
  has_many :customer_mail_deliveries, -> { order(:id) },
           dependent: :destroy, inverse_of: :customer_mail_campaign

  validates :subject, presence: true
  validates :body, presence: true
  validates :customer_mail_deliveries, length: { minimum: 1,
                                                 message: "送信先の顧客を1件以上選んでください" }

  scope :recent, -> { order(created_at: :desc, id: :desc) }

  def recipients_count
    customer_mail_deliveries.size
  end

  def sent_count
    customer_mail_deliveries.count { |delivery| delivery.status == "sent" }
  end
end
