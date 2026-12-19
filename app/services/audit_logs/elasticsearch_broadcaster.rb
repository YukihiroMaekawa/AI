# frozen_string_literal: true

module AuditLogs
  class ElasticsearchBroadcaster
    STREAM = "audit_logs_elasticsearch"

    def self.call(audit_log)
      new.call(audit_log)
    end

    def initialize(cable: ActionCable.server)
      @cable = cable
    end

    def call(audit_log)
      @cable.broadcast(STREAM, { id: audit_log.id })
    rescue StandardError => e
      Rails.logger.error("監査ログのリアルタイム配信に失敗しました: #{e.class}: #{e.message}")
    end
  end
end
