# frozen_string_literal: true

require "rails_helper"

RSpec.describe WebhookDeliveryJob do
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

  # WebhookHttpClient.post を一時的に差し替えてジョブを実行する
  # （minitest/mock が使えないため、特異メソッドを退避・復元する）。
  # 戻り値は送信引数（url:, body:, headers:）
  def perform_with_stubbed_http(response: nil, error: nil)
    captured = nil
    original = WebhookHttpClient.method(:post)
    fake = lambda do |url:, body:, headers:|
      captured = { url: url, body: body, headers: headers }
      raise error if error

      response
    end
    WebhookHttpClient.define_singleton_method(:post) { |**kwargs| fake.call(**kwargs) }
    begin
      WebhookDeliveryJob.perform_now(@delivery.id)
    ensure
      WebhookHttpClient.define_singleton_method(:post, original)
    end
    captured
  end

  it "successful delivery marks succeeded and sends a signed request" do
    captured = perform_with_stubbed_http(response: WebhookHttpClient::Response.new(200))

    @delivery.reload
    expect(@delivery.status).to eq("succeeded")
    expect(@delivery.attempts_count).to eq(1)
    expect(@delivery.last_response_code).to eq(200)
    expect(@delivery.last_error).to be_nil
    expect(@delivery.delivered_at).to be_present
    expect(@delivery.last_attempted_at).to be_present

    attempt = @delivery.webhook_delivery_attempts.sole
    expect(attempt.succeeded).to be_truthy
    expect(attempt.response_code).to eq(200)

    expect(captured[:url]).to eq("https://example.com/hook")
    expect(JSON.parse(captured[:body])).to eq(@delivery.payload)
    headers = captured[:headers]
    expect(headers["X-Webhook-Event"]).to eq("product.created")
    expect(headers["X-Webhook-Delivery-Id"]).to eq(@delivery.id.to_s)
    expected = "sha256=#{OpenSSL::HMAC.hexdigest('SHA256', @webhook.secret, captured[:body])}"
    expect(headers["X-Webhook-Signature"]).to eq(expected)
  end

  # enqueue されたジョブの実行予定時刻（scheduled_at）を epoch 秒で返す
  def scheduled_at_of(job)
    at = job["scheduled_at"]
    at.is_a?(Numeric) ? at.to_f : Time.zone.parse(at.to_s).to_f
  end

  # 再送スケジュールは現在時刻から計算されるため、時刻を固定して
  # 実行タイミング（処理の遅延）に検証結果が左右されないようにする
  it "failed delivery schedules a retry after 1 minute" do
    travel_to Time.zone.local(2026, 12, 1, 12, 0, 0) do
      perform_with_stubbed_http(response: WebhookHttpClient::Response.new(500))

      @delivery.reload
      expect(@delivery.status).to eq("pending")
      expect(@delivery.attempts_count).to eq(1)
      expect(@delivery.last_response_code).to eq(500)
      expect(@delivery.last_error).to eq("HTTP 500")

      attempt = @delivery.webhook_delivery_attempts.sole
      expect(attempt.succeeded).to be_falsey
      expect(attempt.error_message).to eq("HTTP 500")

      job = enqueued_jobs.last
      expect(job["job_class"]).to eq("WebhookDeliveryJob")
      expect(scheduled_at_of(job)).to be_within(5).of(1.minute.from_now.to_f)
    end
  end

  it "retry delays widen (1m, 5m, 30m) and the delivery fails after the last retry" do
    travel_to Time.zone.local(2026, 12, 1, 12, 0, 0) do
      # 1回目失敗 → 1分後に再送
      perform_with_stubbed_http(response: WebhookHttpClient::Response.new(503))
      expect(scheduled_at_of(enqueued_jobs.last)).to be_within(5).of(1.minute.from_now.to_f)

      # 2回目失敗 → 5分後に再送
      perform_with_stubbed_http(response: WebhookHttpClient::Response.new(503))
      expect(scheduled_at_of(enqueued_jobs.last)).to be_within(5).of(5.minutes.from_now.to_f)

      # 3回目失敗 → 30分後に再送
      perform_with_stubbed_http(response: WebhookHttpClient::Response.new(503))
      expect(scheduled_at_of(enqueued_jobs.last)).to be_within(5).of(30.minutes.from_now.to_f)

      # 4回目（再送3回目）失敗 → failed で確定し、それ以上 enqueue しない
      expect {
        perform_with_stubbed_http(response: WebhookHttpClient::Response.new(503))
      }.not_to have_enqueued_job(WebhookDeliveryJob)
      @delivery.reload
      expect(@delivery.status).to eq("failed")
      expect(@delivery.attempts_count).to eq(4)
      expect(@delivery.webhook_delivery_attempts.count).to eq(4)
    end
  end

  it "network errors are recorded as failed attempts and retried" do
    perform_with_stubbed_http(error: Errno::ECONNREFUSED.new)

    @delivery.reload
    expect(@delivery.status).to eq("pending")
    expect(@delivery.attempts_count).to eq(1)
    expect(@delivery.last_response_code).to be_nil
    expect(@delivery.last_error).to include("Errno::ECONNREFUSED")
    attempt = @delivery.webhook_delivery_attempts.sole
    expect(attempt.succeeded).to be_falsey
    expect(attempt.response_code).to be_nil
  end

  it "already finished deliveries are not sent again" do
    @delivery.update!(status: "succeeded")
    expect {
      perform_with_stubbed_http(response: WebhookHttpClient::Response.new(200))
    }.not_to have_enqueued_job(WebhookDeliveryJob)
    expect(@delivery.reload.attempts_count).to eq(0)
  end
end
