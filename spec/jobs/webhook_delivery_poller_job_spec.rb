# frozen_string_literal: true

require "rails_helper"

RSpec.describe WebhookDeliveryPollerJob do
  before do
    webhook = Webhook.create!(name: "配送先", url: "https://example.com/hook",
                              events: %w[product.created])
    @due_delivery = webhook.webhook_deliveries.create!(
      event: "product.created", payload: { "event" => "product.created" }
    )
    @future_delivery = webhook.webhook_deliveries.create!(
      event: "product.created", payload: { "event" => "product.created" },
      next_attempt_at: 1.minute.from_now
    )
  end

  it "claims and enqueues only due pending deliveries once per lease" do
    expect(WebhookDeliveryJob).to receive(:perform_later).with(@due_delivery.id).once
    expect(WebhookDeliveryJob).not_to receive(:perform_now)

    described_class.perform_now
    described_class.perform_now

    expect(@due_delivery.reload.dispatch_claimed_at).to be_within(1.second).of(Time.current)
    expect(@future_delivery.reload.dispatch_claimed_at).to be_nil
  end

  it "reclaims deliveries with an expired dispatch claim" do
    @due_delivery.update!(dispatch_claimed_at: 16.minutes.ago)
    expect(WebhookDeliveryJob).to receive(:perform_later).with(@due_delivery.id).once

    described_class.perform_now
  end
end
