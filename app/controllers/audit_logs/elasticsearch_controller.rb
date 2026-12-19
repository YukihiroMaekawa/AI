# frozen_string_literal: true

module AuditLogs
  class ElasticsearchController < ApplicationController
    def index
      filters = { "query" => "", "feature" => "", "channel" => "",
                  "date_from" => "", "date_to" => "" }
                .merge(params.permit(:query, :feature, :channel, :date_from, :date_to).to_h)
      client = AuditLogs::ElasticsearchClient.new
      logs = []
      pagination = { page: [ params[:page].to_i, 1 ].max, total_pages: 1, total_count: 0 }
      message = if !client.enabled?
        "Elasticsearchは未設定です。接続先URLを設定してください。"
      else
        search = client.search(**filters.symbolize_keys, page: params[:page])
        pagination = search[:pagination]
        logs = search[:logs].map { |log| AuditLogSerializer.summary(log) }
        nil
      end

      render inertia: "audit_logs/elasticsearch/index", props: {
        logs: logs,
        pagination: pagination,
        filters: filters,
        feature_options: AuditLog.feature_options,
        channel_options: AuditLog.channel_options,
        message: message
      }
    rescue AuditLogs::ElasticsearchClient::Error => e
      Rails.logger.error("監査ログのElasticsearch検索に失敗しました: #{e.class}: #{e.message}")
      render inertia: "audit_logs/elasticsearch/index", props: {
        logs: [],
        pagination: pagination || { page: 1, total_pages: 1, total_count: 0 },
        filters: filters || {},
        feature_options: AuditLog.feature_options,
        channel_options: AuditLog.channel_options,
        message: "Elasticsearchに接続できません。設定・稼働状態を確認してください。"
      }
    end
  end
end
