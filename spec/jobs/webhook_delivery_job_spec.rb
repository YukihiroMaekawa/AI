# frozen_string_literal: true

require "rails_helper"

# 送信の組み立て（署名ヘッダー等）は webhook_sender_spec が検証する。
# ここでは送信結果をスタブし、試行履歴・再送・状態遷移だけを検証する。
RSpec.describe WebhookDeliveryJob do
  include WebhookHttpStub
  before do
    @original_adapter = ActiveJob::Base.queue_adapter
    ActiveJob::Base.queue_adapter = :test
  end

  after do
    ActiveJob::Base.queue_adapter = @original_adapter
  end

  before do
    @webhook = Webhook.create!(name: "配送先", url: "https://example.com/hook",
                               events: %w[product.created])
    @delivery = @webhook.webhook_deliveries.create!(
      event: "product.created",
      payload: { "event" => "product.created", "occurred_at" => "2026-11-30T00:00:00.000Z",
                 "data" => { "code" => "SKU-1" } },
      subject_label: "商品 SKU-1"
    )
  end

  context "when the delivery succeeds" do
    before { perform_with_stubbed_sender(result: [ 200, nil ]) }

    it "marks the delivery succeeded with the response code" do
      @delivery.reload
      expect(@delivery.status).to eq("succeeded")
      expect(@delivery.attempts_count).to eq(1)
      expect(@delivery.last_response_code).to eq(200)
      expect(@delivery.last_error).to be_nil
    end

    it "records the delivery and attempt timestamps" do
      @delivery.reload
      expect(@delivery.delivered_at).to be_present
      expect(@delivery.last_attempted_at).to be_present
    end

    it "records a succeeded attempt" do
      attempt = @delivery.webhook_delivery_attempts.sole
      expect(attempt.succeeded).to be_truthy
      expect(attempt.response_code).to eq(200)
    end
  end

  context "when the delivery fails" do
    # 再送スケジュールは現在時刻から計算されるため、時刻を固定して
    # 実行タイミング（処理の遅延）に検証結果が左右されないようにする
    around do |example|
      travel_to(Time.zone.local(2026, 12, 1, 12, 0, 0)) { example.run }
    end

    it "keeps the delivery pending and records the error" do
      perform_with_stubbed_sender(result: [ 500, "HTTP 500" ])

      @delivery.reload
      expect(@delivery.status).to eq("pending")
      expect(@delivery.attempts_count).to eq(1)
      expect(@delivery.last_response_code).to eq(500)
      expect(@delivery.last_error).to eq("HTTP 500")
    end

    it "records a failed attempt" do
      perform_with_stubbed_sender(result: [ 500, "HTTP 500" ])

      attempt = @delivery.webhook_delivery_attempts.sole
      expect(attempt.succeeded).to be_falsey
      expect(attempt.error_message).to eq("HTTP 500")
    end

    it "schedules a retry after 1 minute" do
      perform_with_stubbed_sender(result: [ 500, "HTTP 500" ])

      expect(@delivery.reload.next_attempt_at).to be_within(5.seconds).of(1.minute.from_now)
    end

    it "widens retry delays (1m, 5m, 30m) and fails after the last retry" do
      # 1回目失敗 → 1分後に再送
      perform_with_stubbed_sender(result: [ 503, "HTTP 503" ])
      expect(@delivery.reload.next_attempt_at).to be_within(5.seconds).of(1.minute.from_now)

      # 2回目失敗 → 5分後に再送
      travel 1.minute
      perform_with_stubbed_sender(result: [ 503, "HTTP 503" ])
      expect(@delivery.reload.next_attempt_at).to be_within(5.seconds).of(5.minutes.from_now)

      # 3回目失敗 → 30分後に再送
      travel 5.minutes
      perform_with_stubbed_sender(result: [ 503, "HTTP 503" ])
      expect(@delivery.reload.next_attempt_at).to be_within(5.seconds).of(30.minutes.from_now)

      # 4回目（再送3回目）失敗 → failed で確定し、それ以上 enqueue しない
      travel 30.minutes
      perform_with_stubbed_sender(result: [ 503, "HTTP 503" ])
      @delivery.reload
      expect(@delivery.status).to eq("failed")
      expect(@delivery.attempts_count).to eq(4)
      expect(@delivery.webhook_delivery_attempts.count).to eq(4)
      expect(@delivery.next_attempt_at).to be_nil
    end
  end

  context "when the sender reports a network error" do
    before do
      perform_with_stubbed_sender(result: [ nil, "Errno::ECONNREFUSED: Connection refused" ])
    end

    it "records a failed attempt without a response code and retries" do
      @delivery.reload
      expect(@delivery.status).to eq("pending")
      expect(@delivery.attempts_count).to eq(1)
      expect(@delivery.last_response_code).to be_nil
      expect(@delivery.last_error).to include("Errno::ECONNREFUSED")
    end

    it "records the attempt as failed" do
      attempt = @delivery.webhook_delivery_attempts.sole
      expect(attempt.succeeded).to be_falsey
      expect(attempt.response_code).to be_nil
    end
  end

  it "does not send already finished deliveries again" do
    @delivery.update!(status: "succeeded")
    expect {
      perform_with_stubbed_sender(result: [ 200, nil ])
    }.not_to have_enqueued_job(WebhookDeliveryJob)
    expect(@delivery.reload.attempts_count).to eq(0)
  end

  it "clears the dispatch claim before sending a due delivery" do
    @delivery.update!(dispatch_claimed_at: Time.current)

    perform_with_stubbed_sender(result: [ 200, nil ])

    expect(@delivery.reload.dispatch_claimed_at).to be_nil
  end

  it "does not send a retry before its scheduled time" do
    @delivery.update!(next_attempt_at: 1.minute.from_now)
    sender = perform_with_stubbed_sender(result: [ 200, nil ])

    expect(sender).not_to have_received(:call)
    expect(@delivery.reload.attempts_count).to eq(0)
  end

  it "does not resend when performed again after a successful delivery" do
    perform_with_stubbed_sender(result: [ 200, nil ])
    second_sender = perform_with_stubbed_sender(result: [ 200, nil ])

    expect(second_sender).not_to have_received(:call)
    @delivery.reload
    expect(@delivery.status).to eq("succeeded")
    expect(@delivery.attempts_count).to eq(1)
    expect(@delivery.webhook_delivery_attempts.count).to eq(1)
  end
end
