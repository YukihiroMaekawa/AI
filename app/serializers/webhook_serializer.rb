# frozen_string_literal: true

# Webhook 管理画面の表示用ハッシュ組み立て。
# 一覧・フォーム・詳細の形と、送信履歴（配送・試行）の形をここに集約する。
class WebhookSerializer
  def initialize(webhook)
    @webhook = webhook
  end

  # 一覧用
  def summary
    {
      id: @webhook.id,
      name: @webhook.name,
      url: @webhook.url,
      enabled: @webhook.enabled,
      events_count: @webhook.events.size
    }
  end

  # フォーム用（編集画面ではシークレットも表示する）
  def form
    {
      id: @webhook.id,
      name: @webhook.name,
      url: @webhook.url,
      enabled: @webhook.enabled,
      events: @webhook.events,
      secret: @webhook.secret
    }
  end

  # 詳細用（イベントのラベルつき）
  def detail
    form.merge(
      events_with_labels: @webhook.events.map do |name|
        { name: name, label: Webhooks::EventCatalog.label_for(name) }
      end
    )
  end

  # 送信履歴（配送）1件分。試行履歴も含む
  def self.delivery(delivery)
    {
      id: delivery.id,
      event: delivery.event,
      event_label: delivery.event_label,
      subject_label: delivery.subject_label,
      status: delivery.status,
      status_label: delivery.status_label,
      resendable: delivery.resendable?,
      attempts_count: delivery.attempts_count,
      last_response_code: delivery.last_response_code,
      last_error: delivery.last_error,
      last_attempted_at: format_time(delivery.last_attempted_at),
      created_at: format_time(delivery.created_at),
      attempts: delivery.webhook_delivery_attempts.map { |attempt| attempt(attempt) }
    }
  end

  # 送信試行1件分
  def self.attempt(attempt)
    {
      attempt_number: attempt.attempt_number,
      response_code: attempt.response_code,
      error_message: attempt.error_message,
      succeeded: attempt.succeeded,
      attempted_at: format_time(attempt.created_at)
    }
  end

  def self.format_time(time)
    time&.in_time_zone&.strftime("%Y/%m/%d %H:%M:%S")
  end
  private_class_method :format_time
end
