# frozen_string_literal: true

# マスター・注文・在庫の CRUD を Webhook イベントとして発火する concern。
# 作成・更新は after_commit、削除は削除直前にペイロードを捕捉して
# after_commit で発火する（削除後は関連データが読めないため）。
# イベント名は「<prefix>.created / .updated / .deleted」で、
# prefix はクラス側で webhook_event_prefix として定義する。
# 更新イベントのカスタマイズ（注文のキャンセル判定、在庫の内部更新の抑制など）は
# webhook_update_event をオーバーライドして行う（nil を返すと発火しない）。
module WebhookNotifiable
  extend ActiveSupport::Concern

  included do
    after_commit :dispatch_webhook_created, on: :create
    after_commit :dispatch_webhook_updated, on: :update
    before_destroy :capture_webhook_deleted_payload, prepend: true
    after_commit :dispatch_webhook_deleted, on: :destroy
  end

  class_methods do
    def webhook_event_prefix(value = nil)
      @webhook_event_prefix = value if value
      @webhook_event_prefix || name.underscore
    end
  end

  private

  def webhook_event_prefix
    self.class.webhook_event_prefix
  end

  def dispatch_webhook_created
    event = "#{webhook_event_prefix}.created"
    WebhookDispatcher.dispatch(
      event: event,
      data: WebhookPayload.data_for(event, self),
      subject_label: WebhookPayload.subject_label(self)
    )
  end

  def dispatch_webhook_updated
    event = webhook_update_event
    return if event.nil?

    WebhookDispatcher.dispatch(
      event: event,
      data: WebhookPayload.data_for(event, self),
      subject_label: WebhookPayload.subject_label(self)
    )
  end

  # 更新時に発火するイベント名。既定は "<prefix>.updated"。
  def webhook_update_event
    "#{webhook_event_prefix}.updated"
  end

  def capture_webhook_deleted_payload
    event = "#{webhook_event_prefix}.deleted"
    @webhook_deleted_data = WebhookPayload.data_for(event, self)
    @webhook_deleted_label = WebhookPayload.subject_label(self)
  end

  def dispatch_webhook_deleted
    WebhookDispatcher.dispatch(
      event: "#{webhook_event_prefix}.deleted",
      data: @webhook_deleted_data,
      subject_label: @webhook_deleted_label
    )
  end
end
