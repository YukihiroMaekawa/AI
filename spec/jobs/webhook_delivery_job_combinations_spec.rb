# frozen_string_literal: true

require "rails_helper"

# Webhook 送信の複合条件（C2相当）: 配送状態（未送信／成功済／失敗済／不存在）
# × 試行結果（成功／HTTPエラー）× 試行回数（初回／再送）の組み合わせを固定する。
# 基本の検証は webhook_delivery_job_spec が担う。
RSpec.describe "WebhookDeliveryJob combinations" do
  before do
    @original_adapter = ActiveJob::Base.queue_adapter
    ActiveJob::Base.queue_adapter = :test
  end

  after do
    ActiveJob::Base.queue_adapter = @original_adapter
  end

  before do
    @webhook = Webhook.create!(name: "組合せ配送先", url: "https://example.com/hook",
                               events: %w[product.created])
    @delivery = @webhook.webhook_deliveries.create!(
      event: "product.created",
      payload: { "event" => "product.created", "data" => { "code" => "SKU-1" } },
      subject_label: "商品 SKU-1"
    )
  end

  # WebhookHttpClient.post を一時的に差し替えてジョブを実行する
  # （webhook_delivery_job_spec と同じ方式）。戻り値は送信引数（呼ばれなければ nil）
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

  it "a delivery already marked failed is not sent again" do
    @delivery.update!(status: "failed", attempts_count: 4)

    captured = perform_with_stubbed_http(response: WebhookHttpClient::Response.new(200))

    expect(captured).to be_nil
    expect(@delivery.reload.attempts_count).to eq(4)
    expect(@delivery.webhook_delivery_attempts.count).to eq(0)
  end

  it "a missing delivery is ignored without an error" do
    expect {
      WebhookDeliveryJob.perform_now(999_999_999)
    }.not_to raise_error
  end

  it "succeeds on a retry after a failed first attempt" do
    perform_with_stubbed_http(response: WebhookHttpClient::Response.new(500))
    expect(@delivery.reload.status).to eq("pending")
    expect(@delivery.attempts_count).to eq(1)

    perform_with_stubbed_http(response: WebhookHttpClient::Response.new(200))

    @delivery.reload
    expect(@delivery.status).to eq("succeeded")
    expect(@delivery.attempts_count).to eq(2)
    expect(@delivery.delivered_at).to be_present
    attempts = @delivery.webhook_delivery_attempts.order(:attempt_number)
    expect(attempts.map { |a| [ a.attempt_number, a.succeeded ] }).to eq([ [ 1, false ], [ 2, true ] ])
  end

  it "treats HTTP 201 as success (2xx boundary)" do
    perform_with_stubbed_http(response: WebhookHttpClient::Response.new(201))

    expect(@delivery.reload.status).to eq("succeeded")
    expect(@delivery.last_response_code).to eq(201)
  end

  it "treats HTTP 300 as failure and schedules a retry (2xx boundary)" do
    perform_with_stubbed_http(response: WebhookHttpClient::Response.new(300))

    @delivery.reload
    expect(@delivery.status).to eq("pending")
    expect(@delivery.last_response_code).to eq(300)
    expect(@delivery.last_error).to eq("HTTP 300")
    expect(enqueued_jobs.map { |job| job["job_class"] }).to include("WebhookDeliveryJob")
  end
end
