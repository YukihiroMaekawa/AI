# frozen_string_literal: true

# Webhook 発火の共通窓口。イベントを購読している有効な Webhook ごとに
# 配送（WebhookDelivery）を作成する。送信ジョブは GoodJob のポーラーが、
# コミット済みの配送レコードから投入する。
# 発火側（モデルコールバックと業務サービス）はここだけを呼ぶ。
class Webhooks::Dispatcher
  def self.call(event:, data:, subject_label: nil)
    new(event: event, data: data, subject_label: subject_label).call
  end

  # 業務イベント発火の共通形。対象（subject）からペイロードと対象ラベルを
  # 組み立てて配送する。発火側はイベント名と対象を渡すだけでよい。
  def self.dispatch_event(event, subject, packing_run: nil)
    call(
      event: event,
      data: Webhooks::Payload.data_for(event, subject, packing_run: packing_run),
      subject_label: Webhooks::Payload.subject_label(subject)
    )
  end

  def initialize(event:, data:, subject_label: nil)
    @event = event
    @data = data
    @subject_label = subject_label
  end

  def call
    targets = Webhook.enabled.subscribed_to(@event)
    return if targets.empty?

    payload = {
      "event" => @event,
      "occurred_at" => Time.current.utc.iso8601(3),
      "data" => @data.deep_stringify_keys
    }
    # 全購読先分の配送を1トランザクションにし、途中で失敗して一部の購読先に
    # だけ配送が作られる（部分発火）状態を防ぐ。外側に業務トランザクションが
    # あればその中で作成し、業務更新と配送予定を同時にコミットする
    ApplicationRecord.transaction do
      targets.find_each do |webhook|
        webhook.webhook_deliveries.create!(
          event: @event, payload: payload, subject_label: @subject_label
        )
      end
    end
  end
end
