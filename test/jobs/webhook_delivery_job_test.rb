# frozen_string_literal: true

require "test_helper"

class WebhookDeliveryJobTest < ActiveJob::TestCase
  setup do
    @original_adapter = ActiveJob::Base.queue_adapter
    ActiveJob::Base.queue_adapter = :test
  end

  teardown do
    ActiveJob::Base.queue_adapter = @original_adapter
  end

  setup do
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
  # （Minitest 6 では minitest/mock が使えないため、特異メソッドを退避・復元する）。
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

  test "successful delivery marks succeeded and sends a signed request" do
    captured = perform_with_stubbed_http(response: WebhookHttpClient::Response.new(200))

    @delivery.reload
    assert_equal "succeeded", @delivery.status
    assert_equal 1, @delivery.attempts_count
    assert_equal 200, @delivery.last_response_code
    assert_nil @delivery.last_error
    assert @delivery.delivered_at.present?
    assert @delivery.last_attempted_at.present?

    attempt = @delivery.webhook_delivery_attempts.sole
    assert attempt.succeeded
    assert_equal 200, attempt.response_code

    assert_equal "https://example.com/hook", captured[:url]
    assert_equal @delivery.payload, JSON.parse(captured[:body])
    headers = captured[:headers]
    assert_equal "product.created", headers["X-Webhook-Event"]
    assert_equal @delivery.id.to_s, headers["X-Webhook-Delivery-Id"]
    expected = "sha256=#{OpenSSL::HMAC.hexdigest('SHA256', @webhook.secret, captured[:body])}"
    assert_equal expected, headers["X-Webhook-Signature"]
  end

  # enqueue されたジョブの実行予定時刻（scheduled_at）を epoch 秒で返す
  def scheduled_at_of(job)
    at = job["scheduled_at"]
    at.is_a?(Numeric) ? at.to_f : Time.zone.parse(at.to_s).to_f
  end

  # 再送スケジュールは現在時刻から計算されるため、時刻を固定して
  # 実行タイミング（処理の遅延）に検証結果が左右されないようにする
  test "failed delivery schedules a retry after 1 minute" do
    travel_to Time.zone.local(2026, 12, 1, 12, 0, 0) do
      perform_with_stubbed_http(response: WebhookHttpClient::Response.new(500))

      @delivery.reload
      assert_equal "pending", @delivery.status
      assert_equal 1, @delivery.attempts_count
      assert_equal 500, @delivery.last_response_code
      assert_equal "HTTP 500", @delivery.last_error

      attempt = @delivery.webhook_delivery_attempts.sole
      assert_not attempt.succeeded
      assert_equal "HTTP 500", attempt.error_message

      job = enqueued_jobs.last
      assert_equal "WebhookDeliveryJob", job["job_class"]
      assert_in_delta 1.minute.from_now.to_f, scheduled_at_of(job), 5
    end
  end

  test "retry delays widen (1m, 5m, 30m) and the delivery fails after the last retry" do
    travel_to Time.zone.local(2026, 12, 1, 12, 0, 0) do
      # 1回目失敗 → 1分後に再送
      perform_with_stubbed_http(response: WebhookHttpClient::Response.new(503))
      assert_in_delta 1.minute.from_now.to_f, scheduled_at_of(enqueued_jobs.last), 5

      # 2回目失敗 → 5分後に再送
      perform_with_stubbed_http(response: WebhookHttpClient::Response.new(503))
      assert_in_delta 5.minutes.from_now.to_f, scheduled_at_of(enqueued_jobs.last), 5

      # 3回目失敗 → 30分後に再送
      perform_with_stubbed_http(response: WebhookHttpClient::Response.new(503))
      assert_in_delta 30.minutes.from_now.to_f, scheduled_at_of(enqueued_jobs.last), 5

      # 4回目（再送3回目）失敗 → failed で確定し、それ以上 enqueue しない
      assert_no_enqueued_jobs only: WebhookDeliveryJob do
        perform_with_stubbed_http(response: WebhookHttpClient::Response.new(503))
      end
      @delivery.reload
      assert_equal "failed", @delivery.status
      assert_equal 4, @delivery.attempts_count
      assert_equal 4, @delivery.webhook_delivery_attempts.count
    end
  end

  test "network errors are recorded as failed attempts and retried" do
    perform_with_stubbed_http(error: Errno::ECONNREFUSED.new)

    @delivery.reload
    assert_equal "pending", @delivery.status
    assert_equal 1, @delivery.attempts_count
    assert_nil @delivery.last_response_code
    assert_match "Errno::ECONNREFUSED", @delivery.last_error
    attempt = @delivery.webhook_delivery_attempts.sole
    assert_not attempt.succeeded
    assert_nil attempt.response_code
  end

  test "already finished deliveries are not sent again" do
    @delivery.update!(status: "succeeded")
    assert_no_enqueued_jobs only: WebhookDeliveryJob do
      perform_with_stubbed_http(response: WebhookHttpClient::Response.new(200))
    end
    assert_equal 0, @delivery.reload.attempts_count
  end
end
