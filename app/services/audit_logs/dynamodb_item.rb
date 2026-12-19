# frozen_string_literal: true

# 監査ログ1件を DynamoDB の項目へ変換する。
# キー設計は docs/specs/warehouse-system/audit-logs.md が正。
#   パーティションキー: feature（機能キー）
#   ソートキー:        created_at（時刻 + 監査ログID。同一時刻の衝突回避）
#   GSI（user_id-created_at-index）: user_id + created_at
# 属性は監査ログの全項目。個人情報や本文は記録の時点で
# field_changes / details から除かれているため、ここでは追加の除外をしない。
# user_id が無い行（API・バッチ・Webhook）は GSI の対象外にするため属性を省く。
class AuditLogs::DynamodbItem
  ID_DIGITS = 20

  def self.call(audit_log)
    new(audit_log).call
  end

  def initialize(audit_log)
    @audit_log = audit_log
  end

  def call
    {
      "feature" => @audit_log.feature,
      "created_at" => sort_key,
      "audit_log_id" => @audit_log.id,
      "user_id" => @audit_log.user_id,
      "user_label" => @audit_log.user_label,
      "channel" => @audit_log.channel,
      "action" => @audit_log.action,
      "result" => @audit_log.result,
      "subject_type" => @audit_log.subject_type,
      "subject_id" => @audit_log.subject_id,
      "subject_label" => @audit_log.subject_label,
      "ip_address" => @audit_log.ip_address,
      "http_method" => @audit_log.http_method,
      "path" => @audit_log.path,
      "status_code" => @audit_log.status_code,
      "field_changes" => @audit_log.field_changes.as_json,
      "details" => @audit_log.details.as_json
    }.compact
  end

  private

  # 辞書順が時刻順・ID順になるよう、UTC のマイクロ秒付き ISO8601 + 0埋めIDにする
  def sort_key
    "#{@audit_log.created_at.utc.iso8601(6)}##{@audit_log.id.to_s.rjust(ID_DIGITS, '0')}"
  end
end
