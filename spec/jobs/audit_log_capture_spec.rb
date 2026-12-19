# frozen_string_literal: true

require "rails_helper"

# バッチと Webhook 送信の監査ログ捕捉。
# バッチ内の変更は経路=batch で変更行として残り、details の batch_run_id から
# バッチ管理画面の詳細へ辿れること。Webhook は試行ごとに経路=webhook で残ること。
RSpec.describe "Audit log capture for jobs" do
  include WebhookHttpStub
  describe "batch jobs" do
    it "records batch-run lifecycle and inner changes with channel batch" do
      batch = BatchRun.create!(
        kind: "bulk_allocation", total_count: 1,
        input: { order_ids: [ orders(:ord_001).id ] }
      )
      AuditLog.delete_all

      BulkAllocationJob.perform_now(batch.id)

      batch_logs = AuditLog.where(channel: "batch", subject_type: "BatchRun",
                                  subject_id: batch.id)
      expect(batch_logs.map(&:action).uniq).to eq(%w[execute])
      expect(batch_logs.map { |log| log.field_changes["status"]&.last })
        .to include("processing", "completed")
      expect(batch_logs.first.details["batch_run_id"]).to eq(batch.id)

      order_logs = AuditLog.where(channel: "batch", subject_type: "Order",
                                  subject_id: orders(:ord_001).id)
      expect(order_logs).to be_present
      expect(order_logs.last.field_changes["status"]).to eq([ "pending", "allocated" ])
      expect(order_logs.last.details["batch_run_id"]).to eq(batch.id)
    end


    it "records a failure row when the batch itself fails" do
      batch = BatchRun.create!(kind: "bulk_allocation", total_count: 1, input: {})
      AuditLog.delete_all

      expect { TestJobs::ExplodingJob.perform_now(batch.id) }.to raise_error(RuntimeError)

      log = AuditLog.where(channel: "batch", result: "failure").last
      expect(log).to be_present
      expect(log.feature).to eq("batch_runs")
      expect(log.subject_id).to eq(batch.id)
      # エラーメッセージは入力内容を含み得るため複製せず、例外クラスだけ残す
      expect(log.details["error"]).to be_nil
      expect(log.details["error_class"]).to eq("RuntimeError")
      expect(log.field_changes.to_s).not_to include("kaboom")
    end
  end

  describe "expired stock job" do
    it "records the daily refresh as a batch operation" do
      data = create_stocked_product(code: "SKU-AUDIT-EXP", quantity: 5)
      data[:stock].update!(expiry_date: Date.current - 1, expired_quantity: 0)
      stale_data = create_stocked_product(code: "SKU-AUDIT-EXP-STALE", quantity: 3)
      stale_data[:stock].update!(expiry_date: Date.current + 1, expired_quantity: 3)
      AuditLog.delete_all

      ExpiredStockJob.perform_now

      log = AuditLog.where(channel: "batch", action: "refresh").last
      expect(log).to be_present
      expect(log.feature).to eq("stocks")
      expect(log.result).to eq("success")
      expect(log.details["expired_stock_count"]).to eq(1)

      stock_logs = AuditLog.where(channel: "batch", subject_type: "Stock")
      expect(stock_logs.find_by(subject_id: data[:stock].id).field_changes["expired_quantity"])
        .to eq([ 0, 5 ])
      expect(stock_logs.find_by(subject_id: stale_data[:stock].id).field_changes["expired_quantity"])
        .to eq([ 3, 0 ])
    end
  end

  describe "webhook delivery job" do
    before do
      @webhook = Webhook.create!(name: "監査配送先", url: "https://example.com/hook",
                                 events: %w[product.created])
      @delivery = @webhook.webhook_deliveries.create!(
        event: "product.created",
        payload: { "event" => "product.created", "data" => { "code" => "SKU-001" } },
        subject_label: "商品 SKU-001"
      )
    end


    it "records a successful attempt with channel webhook" do
      perform_with_stubbed_sender(result: [ 200, nil ])

      log = AuditLog.where(channel: "webhook", action: "deliver").last
      expect(log).to be_present
      expect(log.result).to eq("success")
      expect(log.subject_type).to eq("WebhookDelivery")
      expect(log.subject_id).to eq(@delivery.id)
      expect(log.subject_label).to include("監査配送先")
      expect(log.details["webhook_delivery_id"]).to eq(@delivery.id)
      expect(log.details["response_code"]).to eq(200)
    end

    it "records a failed attempt as a failure" do
      perform_with_stubbed_sender(result: [ 500, "HTTP 500" ])

      log = AuditLog.where(channel: "webhook", action: "deliver").last
      expect(log.result).to eq("failure")
      expect(log.details["response_code"]).to eq(500)
      expect(log.details["error"]).to eq("HTTP 500")
    end
  end
end
