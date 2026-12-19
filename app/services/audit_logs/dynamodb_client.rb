# frozen_string_literal: true

require "aws-sdk-dynamodb"

# 監査ログの外部保存（DynamoDB）専用クライアント。AWS SDK への呼び出しは
# このクラスに閉じる。テーブル名は環境変数 AUDIT_LOG_DYNAMODB_TABLE、
# リージョンは AUDIT_LOG_DYNAMODB_REGION、接続先は AUDIT_LOG_DYNAMODB_ENDPOINT
# （ローカルは DynamoDB Local の http://localhost:8000。本番 AWS では未設定）。
# テーブル名かリージョンが未設定なら enabled? が false で、外部保存は行わない
# （STRIPE_SECRET_KEY と同じ fail-closed。put は成功扱いにせず例外にする）。
# 設定はコンストラクタで注入でき、既定は環境変数。
class AuditLogs::DynamodbClient
  class Error < StandardError; end

  USER_INDEX_NAME = "user_id-created_at-index"

  def self.enabled?
    new.enabled?
  end

  def initialize(table: ENV["AUDIT_LOG_DYNAMODB_TABLE"],
                 region: ENV["AUDIT_LOG_DYNAMODB_REGION"],
                 endpoint: ENV["AUDIT_LOG_DYNAMODB_ENDPOINT"],
                 sdk_client: nil)
    @table = table
    @region = region
    @endpoint = endpoint
    @sdk_client = sdk_client
  end

  def enabled?
    @table.present? && @region.present?
  end

  # 項目（DynamodbItem の戻り値）を1件保存する
  def put(item)
    raise Error, "監査ログの DynamoDB 保存は無効です（環境変数が未設定）" unless enabled?

    sdk_client.put_item(table_name: @table, item: item)
  rescue Aws::Errors::ServiceError, Seahorse::Client::NetworkingError => e
    raise Error, "#{e.class}: #{e.message}"
  end

  # ローカル（DynamoDB Local）用のテーブル作成。既に有れば何もしない
  def create_table!
    raise Error, "監査ログの DynamoDB 保存は無効です（環境変数が未設定）" unless enabled?

    sdk_client.create_table(table_definition)
  rescue Aws::DynamoDB::Errors::ResourceInUseException
    nil
  end

  private

  def sdk_client
    @sdk_client ||= Aws::DynamoDB::Client.new(
      { region: @region }.merge(@endpoint.present? ? { endpoint: @endpoint } : {})
    )
  end

  def table_definition
    {
      table_name: @table,
      billing_mode: "PAY_PER_REQUEST",
      attribute_definitions: [
        { attribute_name: "feature", attribute_type: "S" },
        { attribute_name: "created_at", attribute_type: "S" },
        { attribute_name: "user_id", attribute_type: "N" }
      ],
      key_schema: [
        { attribute_name: "feature", key_type: "HASH" },
        { attribute_name: "created_at", key_type: "RANGE" }
      ],
      global_secondary_indexes: [
        {
          index_name: USER_INDEX_NAME,
          key_schema: [
            { attribute_name: "user_id", key_type: "HASH" },
            { attribute_name: "created_at", key_type: "RANGE" }
          ],
          projection: { projection_type: "ALL" }
        }
      ]
    }
  end
end
