# frozen_string_literal: true

module AuditLogs
  class ElasticsearchChannel < ApplicationCable::Channel
    def subscribed
      return reject unless current_user&.can_access?("audit_logs_elasticsearch")

      filter = ElasticsearchLiveFilter.new(
        query: params[:query], feature: params[:feature], channel: params[:filter_channel],
        date_from: params[:date_from], date_to: params[:date_to]
      )

      stream_from ElasticsearchBroadcaster::STREAM do |payload|
        transmit_matching_log(filter, payload)
      end
    end

    private

    def transmit_matching_log(filter, payload)
      return unless payload.is_a?(Hash)

      log = AuditLog.find_by(id: payload["id"] || payload[:id])
      return unless log && filter.matches?(log)

      transmit(log: AuditLogSerializer.summary(log))
    end
  end
end
