# frozen_string_literal: true

require "rails_helper"

RSpec.describe AuditLog do
  def record_log(attrs = {})
    AuditLog.record!(**{
      channel: "screen", feature: "products", action: "create", ip_address: "192.0.2.1"
    }.merge(attrs))
  end

  context "record! with a subject" do
    let(:log) { record_log(subject: products(:one)) }

    it "stores the channel, feature and result" do
      expect(log.channel).to eq("screen")
      expect(log.feature).to eq("products")
      expect(log.result).to eq("success")
    end

    it "stores the subject and generates its label" do
      expect(log.subject_type).to eq("Product")
      expect(log.subject_id).to eq(products(:one).id)
      expect(log.subject_label).to eq("商品 SKU-001")
    end

    it "exposes Japanese labels for channel, feature, action and result" do
      expect(log.channel_label).to eq("画面")
      expect(log.feature_label).to eq("商品")
      expect(log.action_label).to eq("作成")
      expect(log.result_label).to eq("成功")
    end
  end

  it "labels fall back to the key itself for unknown actions" do
    expect(record_log(action: "something_new").action_label).to eq("something_new")
  end

  it "labels packaging size changes in Japanese" do
    log = record_log(changes: {
      "packaging_size" => [ 100, 200 ]
    })

    expect(AuditLogSerializer.changes_for(log).sole)
      .to include(field: "packaging_size", field_label: "梱包サイズ区分")
  end

  # 件数ではなく作ったレコードのID集合で照合する
  # （テーブル全体の件数には依存しない）
  it "filtered narrows by feature and channel" do
    product_log = record_log
    order_log = record_log(feature: "orders", action: "update")
    api_order_log = record_log(channel: "api", feature: "orders", action: "update")

    order_ids = AuditLog.filtered(feature: "orders").map(&:id)
    expect(order_ids).to include(order_log.id, api_order_log.id)
    expect(order_ids).not_to include(product_log.id)

    api_ids = AuditLog.filtered(channel: "api").map(&:id)
    expect(api_ids).to include(api_order_log.id)
    expect(api_ids).not_to include(product_log.id, order_log.id)

    expect(AuditLog.filtered(feature: "products", channel: "api").map(&:id))
      .not_to include(product_log.id, order_log.id, api_order_log.id)
    # 未知の機能キーは絞り込みとして解釈せず、全件を返す（条件なし扱い）
    expect(AuditLog.filtered(feature: "unknown").map(&:id))
      .to include(product_log.id, order_log.id, api_order_log.id)
  end

  it "filtered narrows by date range (inclusive, whole days)" do
    old = record_log
    old.update_column(:created_at, Time.zone.local(2026, 11, 30, 23, 59, 59))
    recent = record_log
    recent.update_column(:created_at, Time.zone.local(2026, 12, 1, 0, 0, 0))

    from_ids = AuditLog.filtered(date_from: "2026-12-01").map(&:id)
    expect(from_ids).to include(recent.id)
    expect(from_ids).not_to include(old.id)

    to_ids = AuditLog.filtered(date_to: "2026-11-30").map(&:id)
    expect(to_ids).to include(old.id)
    expect(to_ids).not_to include(recent.id)

    expect(AuditLog.filtered(date_from: "2026-11-30", date_to: "2026-12-01").map(&:id))
      .to include(recent.id, old.id)
    # 解釈できない日付は条件なしとして扱う
    expect(AuditLog.filtered(date_from: "not-a-date").map(&:id))
      .to include(recent.id, old.id)
  end

  it "requires channel, feature, action and a known result" do
    expect(AuditLog.new(channel: "screen", feature: "products", action: "create",
                        result: "success")).to be_valid
    expect(AuditLog.new(feature: "products", action: "create", result: "success")).not_to be_valid
    expect(AuditLog.new(channel: "screen", feature: "products", action: "create",
                        result: "unknown")).not_to be_valid
  end

  describe "Elasticsearch export" do
    let(:audit_log) do
      AuditLog.new(id: 123, channel: "screen", feature: "products",
                   action: "index", result: "success")
    end

    it "registers the enqueue callback after a successful create commit" do
      expect(AuditLog._commit_callbacks.map(&:filter)).to include(:enqueue_elasticsearch_export)
    end

    it "queues an export only when Elasticsearch is configured" do
      allow(AuditLogs::ElasticsearchClient).to receive(:enabled?).and_return(true)
      expect(AuditLogExportJob).to receive(:perform_later).with(123)

      audit_log.send(:enqueue_elasticsearch_export)
    end

    it "does not queue an export when Elasticsearch is not configured" do
      allow(AuditLogs::ElasticsearchClient).to receive(:enabled?).and_return(false)
      expect(AuditLogExportJob).not_to receive(:perform_later)

      audit_log.send(:enqueue_elasticsearch_export)
    end

    it "keeps the audit operation successful if queuing the export fails" do
      allow(AuditLogs::ElasticsearchClient).to receive(:enabled?).and_return(true)
      allow(AuditLogExportJob).to receive(:perform_later).and_raise(StandardError, "queue unavailable")

      expect { audit_log.send(:enqueue_elasticsearch_export) }.not_to raise_error
    end
  end

  context "external save to DynamoDB" do
    include ActiveJob::TestHelper

    around do |example|
      original = ActiveJob::Base.queue_adapter
      ActiveJob::Base.queue_adapter = :test
      example.run
      ActiveJob::Base.queue_adapter = original
    end

    it "enqueues the export job when the external save is enabled" do
      allow(AuditLogs::DynamodbClient).to receive(:enabled?).and_return(true)

      log = nil
      expect { log = record_log }.to have_enqueued_job(AuditLogDynamodbJob)
      expect(AuditLogDynamodbJob).to have_been_enqueued.with(log.id)
    end

    it "does not enqueue when the environment variables are unset" do
      allow(AuditLogs::DynamodbClient).to receive(:enabled?).and_return(false)

      expect { record_log }.not_to have_enqueued_job(AuditLogDynamodbJob)
    end

    it "keeps the audit log when enqueueing fails" do
      allow(AuditLogs::DynamodbClient).to receive(:enabled?).and_return(true)
      allow(AuditLogDynamodbJob).to receive(:perform_later).and_raise(StandardError, "down")
      allow(Rails.logger).to receive(:error)

      expect { record_log }.to change(AuditLog, :count).by(1)
    end
  end
end
