# frozen_string_literal: true

# Webhook 1件への配送。イベント発生時に購読先ごとに作られ、
# WebhookDeliveryJob が非同期に送信する。試行履歴は WebhookDeliveryAttempt に残る。
class WebhookDelivery < ApplicationRecord
  belongs_to :webhook
  has_many :webhook_delivery_attempts, -> { order(:attempt_number) },
           dependent: :destroy, inverse_of: :webhook_delivery

  STATUSES = {
    "pending" => "送信待ち",
    "succeeded" => "成功",
    "failed" => "失敗"
  }.freeze

  enum :status, { pending: "pending", succeeded: "succeeded", failed: "failed" }, validate: true

  validates :event, presence: true

  def status_label
    STATUSES[status]
  end

  def event_label
    WebhookEventCatalog.label_for(event)
  end
end
