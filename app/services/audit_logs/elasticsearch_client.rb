# frozen_string_literal: true

require "net/http"

module AuditLogs
  class ElasticsearchClient
    DEFAULT_INDEX = "audit_logs"
    TIMEOUT_SECONDS = 5

    class Error < StandardError; end

    def self.enabled?
      new.enabled?
    end

    def self.call(audit_log, url: ENV["AUDIT_LOG_ELASTICSEARCH_URL"],
                  index: ENV.fetch("AUDIT_LOG_ELASTICSEARCH_INDEX", DEFAULT_INDEX))
      new(url: url, index: index).call(audit_log)
    end

    def initialize(url: ENV["AUDIT_LOG_ELASTICSEARCH_URL"],
                   index: ENV.fetch("AUDIT_LOG_ELASTICSEARCH_INDEX", DEFAULT_INDEX))
      @url = url
      @index = index
    end

    def enabled?
      @url.present?
    end

    def call(audit_log)
      return false unless enabled?

      ensure_index
      response = request(Net::HTTP::Put, "#{index_path}/_doc/#{audit_log.id}",
                         JSON.generate(document_attributes(audit_log)))
      ensure_success!(response, [ 200, 201 ])
      true
    end

    def search(query: nil, feature: nil, channel: nil, date_from: nil, date_to: nil, page: 1)
      raise Error, "監査ログの Elasticsearch 保存は無効です（環境変数が未設定）" unless enabled?

      page = [ [ (page || 1).to_i, 1 ].max, 500 ].min
      response = request(Net::HTTP::Post, "#{index_path}/_search", JSON.generate(search_body(
        query: query, feature: feature, channel: channel,
        date_from: date_from, date_to: date_to, page: page
      )))
      ensure_success!(response, [ 200 ])
      body = JSON.parse(response.body)
      total = body.dig("hits", "total")
      total_count = total.is_a?(Hash) ? total.fetch("value", 0) : total.to_i
      {
        logs: body.dig("hits", "hits").map { |hit| AuditLog.new(hit.fetch("_source")) },
        pagination: {
          page: page,
          total_pages: [ [ (total_count / 20.0).ceil, 1 ].max, 500 ].min,
          total_count: total_count
        }
      }
    rescue Error
      raise
    rescue StandardError => e
      raise Error, "#{e.class}: #{e.message}"
    end

    private

    def document_attributes(audit_log)
      audit_log.attributes.merge(
        "created_at" => audit_log.created_at&.utc&.iso8601(6),
        "updated_at" => audit_log.updated_at&.utc&.iso8601(6)
      )
    end

    def search_body(query:, feature:, channel:, date_from:, date_to:, page:)
      filters = []
      filters << { term: { feature: feature } } if AuditLog::FEATURES.key?(feature)
      filters << { term: { channel: channel } } if AuditLog::CHANNELS.key?(channel)
      from = AuditLog.parse_date(date_from)
      to = AuditLog.parse_date(date_to)
      range = {}
      range[:gte] = from.beginning_of_day.iso8601 if from
      range[:lte] = to.end_of_day.iso8601 if to
      filters << { range: { created_at: range } } if range.any?

      bool = { filter: filters }
      if query.present?
        bool[:must] = [ {
          simple_query_string: {
            query: query.to_s.truncate(2_000),
            fields: [ "feature", "channel", "action", "result", "subject_label",
                      "user_label.text", "path", "field_changes.*", "details.*" ],
            default_operator: "and"
          }
        } ]
      end

      {
        from: (page - 1) * 20,
        size: 20,
        query: { bool: bool },
        sort: [ { created_at: { order: "desc" } }, { id: { order: "desc" } } ]
      }
    end

    def ensure_index
      response = request(Net::HTTP::Head, index_path)
      return if response.code.to_i == 200
      raise Error, "Elasticsearch index check failed (HTTP #{response.code})" unless response.code.to_i == 404

      response = request(Net::HTTP::Put, index_path, JSON.generate(index_mapping))
      return if [ 200, 201 ].include?(response.code.to_i)
      return if response.code.to_i == 400 && response.body.to_s.include?("resource_already_exists_exception")

      ensure_success!(response, [ 200, 201 ])
    end

    def index_mapping
      {
        mappings: {
          dynamic_templates: [
            {
              audit_log_strings: {
                match_mapping_type: "string",
                mapping: {
                  type: "text",
                  fields: { keyword: { type: "keyword", ignore_above: 256 } }
                }
              }
            }
          ],
          properties: {
            id: { type: "long" },
            created_at: { type: "date" },
            updated_at: { type: "date" },
            channel: { type: "keyword" },
            feature: { type: "keyword" },
            action: { type: "keyword" },
            result: { type: "keyword" },
            subject_type: { type: "keyword" },
            subject_id: { type: "long" },
            subject_label: { type: "text", fields: { keyword: { type: "keyword" } } },
            user_id: { type: "long" },
            user_label: { type: "keyword", fields: { text: { type: "text" } } },
            ip_address: { type: "ip" },
            http_method: { type: "keyword" },
            path: { type: "text", fields: { keyword: { type: "keyword" } } },
            status_code: { type: "integer" },
            field_changes: { type: "object", dynamic: true },
            details: { type: "object", dynamic: true }
          }
        }
      }
    end

    def index_path
      "/#{URI.encode_www_form_component(@index).gsub("+", "%20")}"
    end

    def request(request_class, path, body = nil)
      base_uri = URI.parse(@url)
      unless %w[http https].include?(base_uri.scheme) && base_uri.host
        raise Error, "AUDIT_LOG_ELASTICSEARCH_URL must be an HTTP(S) URL"
      end

      uri = base_uri.dup
      uri.path = "#{base_uri.path.to_s.sub(%r{/+\z}, "")}#{path}"
      uri.query = nil
      http = Net::HTTP.new(uri.host, uri.port)
      http.use_ssl = uri.scheme == "https"
      http.open_timeout = TIMEOUT_SECONDS
      http.read_timeout = TIMEOUT_SECONDS
      http.write_timeout = TIMEOUT_SECONDS

      http_request = request_class.new(uri)
      if body
        http_request["Content-Type"] = "application/json"
        http_request.body = body
      end
      http.request(http_request)
    end

    def ensure_success!(response, accepted_codes)
      return if accepted_codes.include?(response.code.to_i)

      raise Error, "Elasticsearch request failed (HTTP #{response.code})"
    end
  end
end
