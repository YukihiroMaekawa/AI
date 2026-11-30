# frozen_string_literal: true

# Webhook 発火の共通窓口。イベントを購読している有効な Webhook ごとに
# 配送（WebhookDelivery）を作成し、配送ジョブを enqueue する。
# 発火側（モデルコールバックと業務サービス）はここだけを呼ぶ。
class WebhookDispatcher
  def self.dispatch(event:, data:, subject_label: nil)
    new(event: event, data: data, subject_label: subject_label).dispatch
  end

  def initialize(event:, data:, subject_label: nil)
    @event = event
    @data = data
    @subject_label = subject_label
  end

  def dispatch
    targets = Webhook.enabled.subscribed_to(@event)
    return if targets.empty?

    payload = {
      "event" => @event,
      "occurred_at" => Time.current.utc.iso8601(3),
      "data" => @data.deep_stringify_keys
    }
    targets.find_each do |webhook|
      delivery = webhook.webhook_deliveries.create!(
        event: @event, payload: payload, subject_label: @subject_label
      )
      WebhookDeliveryJob.perform_later(delivery.id)
    end
  end
end
