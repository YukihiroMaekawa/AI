# frozen_string_literal: true

# Webhook送信の状況（ステータス別件数と直近の送信結果。
# 送信先URLとペイロードは含めない）
class AiAssistant::Tools::WebhookDeliveries < AiAssistant::Tools::Base
  def self.definition
    {
      name: "webhook_deliveries",
      description: "Webhook送信の状況（送信待ち・成功・失敗の件数と直近の送信結果）",
      parameters: {
        type: "OBJECT",
        properties: {
          status: { type: "STRING", description: status_description(WebhookDelivery::STATUSES) }
        }
      }
    }
  end

  def call
    status = args["status"]
    if (error = invalid_status_error(status, WebhookDelivery::STATUSES))
      return error
    end

    deliveries = WebhookDelivery.includes(:webhook).order(created_at: :desc, id: :desc)
    deliveries = deliveries.where(status: status) if status.present?
    {
      pending_count: WebhookDelivery.where(status: "pending").count,
      failed_count: WebhookDelivery.where(status: "failed").count,
      deliveries: deliveries.limit(LIMIT).map do |delivery|
        {
          id: delivery.id,
          webhook_name: delivery.webhook.name,
          event_label: delivery.event_label,
          subject_label: delivery.subject_label,
          status_label: delivery.status_label,
          attempts_count: delivery.attempts_count,
          last_response_code: delivery.last_response_code,
          last_error: delivery.last_error,
          created_at: delivery.created_at.iso8601,
          delivered_at: delivery.delivered_at&.iso8601
        }
      end
    }
  end
end
