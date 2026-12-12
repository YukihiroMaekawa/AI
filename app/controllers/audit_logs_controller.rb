# frozen_string_literal: true

# 監査ログ閲覧画面。全操作の記録を日付範囲・機能・経路で絞り込んで表示する。
# この画面自身の閲覧は監査ログに記録しない（AuditLogging 側で除外）。
class AuditLogsController < ApplicationController
  def index
    logs, pagination = paginate(AuditLog.filtered(**filter_params_for(AuditLog)))
    render inertia: "audit_logs/index", props: {
      logs: logs.map { |log| AuditLogSerializer.summary(log) },
      pagination: pagination,
      filters: filter_params_for(AuditLog),
      feature_options: AuditLog.feature_options,
      channel_options: AuditLog.channel_options
    }
  end
end
