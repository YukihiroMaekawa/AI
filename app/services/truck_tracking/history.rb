# frozen_string_literal: true

require "aws-sdk-dynamodb"

class TruckTracking::History
  class Error < StandardError; end

  def self.call(truck_id:, from:, to:, **options)
    new(**options).call(truck_id: truck_id, from: from, to: to)
  end

  def initialize(table: ENV["TRACK_LOCATION_DYNAMODB_TABLE"],
                 region: ENV["TRACK_LOCATION_DYNAMODB_REGION"],
                 endpoint: ENV["TRACK_LOCATION_DYNAMODB_ENDPOINT"],
                 sdk_client: nil)
    @table = table
    @region = region
    @endpoint = endpoint
    @sdk_client = sdk_client
  end

  def enabled?
    @table.present? && @region.present?
  end

  def call(truck_id:, from:, to:)
    return [] if ENV["TRACK_LOCATION_MOCK"] == "1"
    return [] unless enabled?
    raise ArgumentError, "from must be earlier than to" if from > to

    items = []
    query = query_params(truck_id, from, to)
    loop do
      response = sdk_client.query(query)
      items.concat(response.items)
      break if response.last_evaluated_key.blank?

      query[:exclusive_start_key] = response.last_evaluated_key
    end
    items.filter_map { |item| serialize(item) }.sort_by { |location| location[:recorded_at] }
  rescue Aws::Errors::ServiceError, Seahorse::Client::NetworkingError => e
    raise Error, "#{e.class}: #{e.message}"
  end

  def create_table!
    raise Error, "軌跡の DynamoDB 保存は無効です（環境変数が未設定）" unless enabled?

    sdk_client.create_table(
      table_name: @table,
      billing_mode: "PAY_PER_REQUEST",
      attribute_definitions: [
        { attribute_name: "truck_id", attribute_type: "S" },
        { attribute_name: "recorded_at", attribute_type: "S" }
      ],
      key_schema: [
        { attribute_name: "truck_id", key_type: "HASH" },
        { attribute_name: "recorded_at", key_type: "RANGE" }
      ]
    )
  rescue Aws::DynamoDB::Errors::ResourceInUseException
    nil
  end

  private

  def query_params(truck_id, from, to)
    {
      table_name: @table,
      key_condition_expression: "#truck_id = :truck_id AND #recorded_at BETWEEN :from AND :to",
      expression_attribute_names: {
        "#truck_id" => "truck_id",
        "#recorded_at" => "recorded_at"
      },
      expression_attribute_values: {
        ":truck_id" => { "S" => truck_id.to_s },
        ":from" => { "S" => from.utc.iso8601(6) },
        ":to" => { "S" => to.utc.iso8601(6) }
      },
      scan_index_forward: true
    }
  end

  def serialize(item)
    latitude = Float(attribute(item, "latitude"))
    longitude = Float(attribute(item, "longitude"))
    recorded_at = Time.zone.parse(attribute(item, "recorded_at").to_s)
    return unless recorded_at && latitude.finite? && longitude.finite?
    return unless (-90..90).cover?(latitude) && (-180..180).cover?(longitude)

    { latitude: latitude, longitude: longitude, recorded_at: recorded_at.iso8601 }
  rescue TypeError, ArgumentError
    nil
  end

  def attribute(item, key)
    value = item[key] || item[key.to_sym]
    return value unless value.is_a?(Hash)

    value["S"] || value[:S] || value["N"] || value[:N]
  end

  def sdk_client
    @sdk_client ||= Aws::DynamoDB::Client.new(
      { region: @region }.merge(@endpoint.present? ? { endpoint: @endpoint } : {})
    )
  end
end
