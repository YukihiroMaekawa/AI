# frozen_string_literal: true

# GoodJob が定期実行し、送信期限を過ぎたアウトボックス行を claim して配送ジョブを積む。
class WebhookDeliveryPollerJob < ApplicationJob
  queue_as :default

  BATCH_SIZE = 100
  CLAIM_TIMEOUT = 15.minutes

  def perform
    now = Time.current
    WebhookDelivery.transaction do
      WebhookDelivery.pending
                      .where("next_attempt_at <= ?", now)
                      .where("dispatch_claimed_at IS NULL OR dispatch_claimed_at <= ?", now - CLAIM_TIMEOUT)
                      .order(:next_attempt_at, :id)
                      .limit(BATCH_SIZE)
                      .lock("FOR UPDATE SKIP LOCKED")
                      .each do |delivery|
        delivery.update!(dispatch_claimed_at: now)
        WebhookDeliveryJob.perform_later(delivery.id)
      end
    end
  end
end
