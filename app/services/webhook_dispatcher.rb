# frozen_string_literal: true

# Webhook 発火の共通窓口。イベントを購読している有効な Webhook ごとに
# 配送（WebhookDelivery）を作成し、配送ジョブを enqueue する。
# 発火側（モデルコールバックと業務サービス）はここだけを呼ぶ。
class WebhookDispatcher
  def self.dispatch(event:, data:, subject_label: nil)
    new(event: event, data: data, subject_label: subject_label).dispatch
  end

  # 業務イベント発火の共通形。対象（subject）からペイロードと対象ラベルを
  # 組み立てて配送する。発火側はイベント名と対象を渡すだけでよい。
  def self.dispatch_event(event, subject, packing_run: nil)
    dispatch(
      event: event,
      data: WebhookPayload.data_for(event, subject, packing_run: packing_run),
      subject_label: WebhookPayload.subject_label(subject)
    )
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
    # 全購読先分の配送作成とジョブ投入を1トランザクションにし、
    # 途中で失敗して一部の購読先にだけ配送が作られる（部分発火）状態を防ぐ
    ApplicationRecord.transaction do
      targets.find_each do |webhook|
        delivery = webhook.webhook_deliveries.create!(
          event: @event, payload: payload, subject_label: @subject_label
        )
        WebhookDeliveryJob.perform_later(delivery.id)
      end
    end
  end
end
