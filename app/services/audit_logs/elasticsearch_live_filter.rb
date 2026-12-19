# frozen_string_literal: true

module AuditLogs
  class ElasticsearchLiveFilter
    def initialize(query: nil, feature: nil, channel: nil, date_from: nil, date_to: nil)
      @query = query.to_s.truncate(2_000).downcase.split
      @feature = feature if AuditLog::FEATURES.key?(feature)
      @channel = channel if AuditLog::CHANNELS.key?(channel)
      @date_from = AuditLog.parse_date(date_from)
      @date_to = AuditLog.parse_date(date_to)
    end

    def matches?(log)
      return false if @feature && log.feature != @feature
      return false if @channel && log.channel != @channel
      return false if @date_from && log.created_at < @date_from.beginning_of_day
      return false if @date_to && log.created_at > @date_to.end_of_day

      query_matches?(log)
    end

    private

    def query_matches?(log)
      return true if @query.empty?

      searchable_text = [
        log.feature, log.channel, log.action, log.result, log.subject_label,
        log.user_label, log.path, log.field_changes, log.details
      ].map(&:to_s).join(" ").downcase

      @query.all? { |term| searchable_text.include?(term) }
    end
  end
end
