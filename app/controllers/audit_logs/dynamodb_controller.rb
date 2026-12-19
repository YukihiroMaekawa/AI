# frozen_string_literal: true

module AuditLogs
  class DynamodbController < ApplicationController
    def index
      filters = { "feature" => "", "user_id" => "", "date_from" => "", "date_to" => "" }
                .merge(params.permit(:feature, :user_id, :date_from, :date_to).to_h)
      client = AuditLogs::DynamodbClient.new
      logs = []
      next_cursor = nil
      message = if !client.enabled?
        "DynamoDBは未設定です。テーブル名とリージョンを設定してください。"
      elsif filters["feature"].blank? && filters["user_id"].blank?
        "機能または操作ユーザーIDを指定して検索してください。"
      else
        search = AuditLogs::DynamodbSearch.call(
          client: client, **filters.symbolize_keys, cursor: params[:cursor]
        )
        next_cursor = search[:next_cursor]
        logs = search[:logs].map { |log| AuditLogSerializer.summary(log) }
        nil
      end

      render inertia: "audit_logs/dynamodb/index", props: {
        logs: logs,
        filters: filters,
        next_cursor: next_cursor,
        feature_options: AuditLog.feature_options,
        message: message
      }
    rescue AuditLogs::DynamodbClient::Error, AuditLogs::DynamodbSearch::Error => e
      Rails.logger.error("監査ログのDynamoDB検索に失敗しました: #{e.class}: #{e.message}")
      render inertia: "audit_logs/dynamodb/index", props: {
        logs: [],
        filters: filters || {},
        next_cursor: nil,
        feature_options: AuditLog.feature_options,
        message: "DynamoDBに接続できないか、検索条件が正しくありません。設定・稼働状態を確認してください。"
      }
    end
  end
end
