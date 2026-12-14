# frozen_string_literal: true

require "rails_helper"

# ジョブ再実行の冪等性（候補6）の並行実行テスト。
# 同じバッチ・同じWebhook配送のジョブが同時に2件走っても、
# 処理・送信は1回だけになることを確認する。
# スレッドから互いのコミットが見える必要があるため、トランザクション
# フィクスチャは使わず、作ったレコードは after で片付ける。
RSpec.describe "job idempotency under concurrency" do
  self.use_transactional_tests = false

  after do
    if @delivery
      AuditLog.where(subject_type: "WebhookDelivery", subject_id: @delivery.id).delete_all
      WebhookDeliveryAttempt.where(webhook_delivery_id: @delivery.id).delete_all
      WebhookDelivery.where(id: @delivery.id).delete_all
    end
    Webhook.where(id: @webhook.id).delete_all if @webhook
    if @batch
      AuditLog.where(subject_type: "BatchRun", subject_id: @batch.id).delete_all
      BatchRun.where(id: @batch.id).delete_all
    end
  end

  # 2スレッドで同じ操作を同時に実行する
  def run_concurrently(&operation)
    ready = Queue.new
    go = Queue.new
    threads = 2.times.map do
      Thread.new do
        ActiveRecord::Base.connection_pool.with_connection do
          ready << true
          go.pop
          operation.call
        end
      end
    end
    2.times { ready.pop }
    2.times { go << true }
    threads.each(&:join)
  end

  it "running the same batch concurrently executes run_batch only once" do
    TestJobs::CountingJob.reset!
    @batch = BatchRun.create!(kind: "bulk_allocation", total_count: 1)

    run_concurrently { TestJobs::CountingJob.perform_now(@batch.id) }

    expect(TestJobs::CountingJob.run_count).to eq(1)
    expect(@batch.reload.status).to eq("completed")
    expect(@batch.success_count).to eq(1)
  end

  it "delivering the same webhook concurrently sends only once" do
    @webhook = Webhook.create!(name: "配送先", url: "https://example.com/hook",
                               events: %w[product.created])
    @delivery = @webhook.webhook_deliveries.create!(
      event: "product.created",
      payload: { "event" => "product.created", "data" => { "code" => "SKU-1" } },
      subject_label: "商品 SKU-1"
    )
    send_count = 0
    mutex = Mutex.new
    sender = instance_double(Webhooks::Sender)
    allow(sender).to receive(:call) do
      mutex.synchronize { send_count += 1 }
      # 送信中に後発ジョブが割り込める時間を確保する
      sleep 0.2
      [ 200, nil ]
    end
    allow(Webhooks::Sender).to receive(:new).and_return(sender)

    run_concurrently { WebhookDeliveryJob.perform_now(@delivery.id) }

    expect(send_count).to eq(1)
    @delivery.reload
    expect(@delivery.status).to eq("succeeded")
    expect(@delivery.attempts_count).to eq(1)
    expect(@delivery.webhook_delivery_attempts.count).to eq(1)
  end
end
