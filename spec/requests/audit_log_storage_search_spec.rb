# frozen_string_literal: true

require "rails_helper"

RSpec.describe "Audit log storage search screens" do
  let(:log) do
    AuditLog.new(
      id: 42, feature: "products", channel: "screen", action: "update",
      result: "success", field_changes: {}, details: {},
      created_at: Time.zone.parse("2026-12-01T10:00:00Z")
    )
  end

  describe "DynamoDB" do
    it "searches the selected feature partition and displays its logs" do
      client = instance_double(AuditLogs::DynamodbClient, enabled?: true)
      dynamodb_response = instance_double(Aws::DynamoDB::Types::QueryOutput,
                                          items: [ AuditLogs::DynamodbItem.call(log) ],
                                          last_evaluated_key: nil)
      expect(client).to receive(:query).with(
        feature: "products", user_id: nil, date_from: "", date_to: "", cursor: nil
      ).and_return(dynamodb_response)
      allow(AuditLogs::DynamodbClient).to receive(:new).and_return(client)

      get dynamodb_audit_logs_path, params: { feature: "products" }

      expect(response).to have_http_status(:success)
      expect(inertia_component).to eq("audit_logs/dynamodb/index")
      expect(inertia_prop_values("logs", "id")).to eq([ 42 ])
    end

    it "clearly reports when the external store is not configured" do
      allow(AuditLogs::DynamodbClient).to receive(:new)
        .and_return(instance_double(AuditLogs::DynamodbClient, enabled?: false))

      get dynamodb_audit_logs_path

      expect(inertia_props.fetch("message")).to include("DynamoDBは未設定です")
    end

    it "reports a failed external connection instead of an empty result" do
      client = instance_double(AuditLogs::DynamodbClient, enabled?: true)
      allow(client).to receive(:query).and_raise(AuditLogs::DynamodbClient::Error, "offline")
      allow(AuditLogs::DynamodbClient).to receive(:new).and_return(client)

      get dynamodb_audit_logs_path, params: { feature: "products" }

      expect(inertia_props.fetch("message")).to include("DynamoDBに接続できない")
    end
  end

  describe "Elasticsearch" do
    it "combines full-text and structured filters and displays its logs" do
      client = instance_double(AuditLogs::ElasticsearchClient, enabled?: true)
      result = {
        logs: [ log ],
        pagination: { page: 1, total_pages: 1, total_count: 1 }
      }
      expect(client).to receive(:search).with(
        query: "更新", feature: "products", channel: "screen",
        date_from: "", date_to: "", page: nil
      ).and_return(result)
      allow(AuditLogs::ElasticsearchClient).to receive(:new).and_return(client)

      get elasticsearch_audit_logs_path,
          params: { query: "更新", feature: "products", channel: "screen" }

      expect(response).to have_http_status(:success)
      expect(inertia_component).to eq("audit_logs/elasticsearch/index")
      expect(inertia_prop_values("logs", "id")).to eq([ 42 ])
    end

    it "clearly reports when Elasticsearch is unavailable" do
      allow(AuditLogs::ElasticsearchClient).to receive(:new)
        .and_return(instance_double(AuditLogs::ElasticsearchClient, enabled?: false))

      get elasticsearch_audit_logs_path

      expect(inertia_props.fetch("message")).to include("Elasticsearchは未設定です")
    end

    it "reports a failed external connection instead of an empty result" do
      client = instance_double(AuditLogs::ElasticsearchClient, enabled?: true)
      allow(client).to receive(:search)
        .and_raise(AuditLogs::ElasticsearchClient::Error, "offline")
      allow(AuditLogs::ElasticsearchClient).to receive(:new).and_return(client)

      get elasticsearch_audit_logs_path

      expect(inertia_props.fetch("message")).to include("Elasticsearchに接続できません")
    end
  end
end
