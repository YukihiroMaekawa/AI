# frozen_string_literal: true

require "rails_helper"

RSpec.describe AuditLogs::DynamodbClient do
  let(:sdk) { instance_double(Aws::DynamoDB::Client) }

  def client(table: "audit_logs", region: "ap-northeast-1")
    described_class.new(table: table, region: region, endpoint: "http://localhost:8000", sdk_client: sdk)
  end

  it "is enabled only when both table and region are set" do
    expect(client.enabled?).to be(true)
    expect(client(table: nil).enabled?).to be(false)
    expect(client(region: "").enabled?).to be(false)
  end

  it "refuses to write when disabled instead of treating it as success" do
    expect(sdk).not_to receive(:put_item)

    expect { client(table: nil).put({ "feature" => "products" }) }
      .to raise_error(described_class::Error)
  end

  it "puts the item into the configured table" do
    expect(sdk).to receive(:put_item).with(table_name: "audit_logs", item: { "feature" => "products" })

    client.put({ "feature" => "products" })
  end

  it "queries the feature partition in descending order with a page limit" do
    expect(sdk).to receive(:query) do |params|
      expect(params[:key_condition_expression]).to eq("#partition = :partition")
      expect(params[:expression_attribute_values]).to eq(":partition" => "products")
      expect(params[:scan_index_forward]).to be(false)
      expect(params[:limit]).to eq(20)
    end

    client.query(feature: "products")
  end

  it "uses the user index and date range for user searches" do
    expect(sdk).to receive(:query) do |params|
      expect(params[:index_name]).to eq(described_class::USER_INDEX_NAME)
      expect(params[:key_condition_expression]).to include("#partition = :partition")
      expect(params[:key_condition_expression]).to include("#created_at BETWEEN")
      expect(params[:expression_attribute_values][":partition"]).to eq(42)
    end

    client.query(user_id: "42", date_from: "2026-12-01", date_to: "2026-12-02")
  end

  it "wraps AWS errors" do
    allow(sdk).to receive(:put_item)
      .and_raise(Aws::DynamoDB::Errors::ServiceError.new(nil, "boom"))

    expect { client.put({ "feature" => "products" }) }
      .to raise_error(described_class::Error, /boom/)
  end

  it "creates the table with the feature/created_at key and the user_id GSI" do
    expect(sdk).to receive(:create_table) do |definition|
      expect(definition[:table_name]).to eq("audit_logs")
      expect(definition[:key_schema].map { |k| k[:attribute_name] }).to eq(%w[feature created_at])
      gsi = definition[:global_secondary_indexes].first
      expect(gsi[:index_name]).to eq("user_id-created_at-index")
      expect(gsi[:key_schema].map { |k| k[:attribute_name] }).to eq(%w[user_id created_at])
    end

    client.create_table!
  end

  it "ignores an already existing table" do
    allow(sdk).to receive(:create_table)
      .and_raise(Aws::DynamoDB::Errors::ResourceInUseException.new(nil, "exists"))

    expect { client.create_table! }.not_to raise_error
  end
end
