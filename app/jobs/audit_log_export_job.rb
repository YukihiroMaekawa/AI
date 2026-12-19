# frozen_string_literal: true

class AuditLogExportJob < ApplicationJob
  queue_as :default

  def perform(audit_log_id)
    audit_log = AuditLog.find_by(id: audit_log_id)
    return unless audit_log

    return unless AuditLogs::ElasticsearchClient.call(audit_log)

    AuditLogs::ElasticsearchBroadcaster.call(audit_log)
  rescue StandardError => e
    Rails.logger.error("監査ログのElasticsearch保存に失敗しました: #{e.class}")
    raise
  end
end
