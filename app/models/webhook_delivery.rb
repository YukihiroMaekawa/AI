# frozen_string_literal: true

# Webhook 1件への配送。イベント発生時に購読先ごとに作られ、
# WebhookDeliveryJob が非同期に送信する。試行履歴は WebhookDeliveryAttempt に残る。
class WebhookDelivery < ApplicationRecord
  include HasLabels

  has_label :status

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

  before_validation :schedule_initial_attempt, on: :create

  def event_label
    Webhooks::EventCatalog.label_for(event)
  end

  # 管理画面から手動再送できるか（判定はサーバー側が持ち、画面は表示に徹する）。
  # 自動リトライを使い切った失敗だけが対象で、送信待ち・成功は再送しない
  # （成功の再送は重複通知になるため）
  def resendable?
    failed?
  end

  # 手動再送。元の配送と試行履歴はそのまま残し、同じペイロードの
  # 新しい配送を作成する（自動リトライも改めて行う）。
  # ペイロードの occurred_at は元のイベント発生時刻のままで、
  # 署名のタイムスタンプは送信時に新しく付く
  def resend!
    raise ArgumentError, "失敗した配送のみ再送できます" unless resendable?

    webhook.webhook_deliveries.create!(
      event: event, payload: payload, subject_label: subject_label
    )
  end

  private

  def schedule_initial_attempt
    self.next_attempt_at ||= Time.current
  end
end
