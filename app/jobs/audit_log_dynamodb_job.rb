# frozen_string_literal: true

# 監査ログ1件を DynamoDB へ保存するジョブ。記録の応答を遅くしないよう非同期で行う。
# PostgreSQL 側の記録が正で、外部保存の失敗は本体の処理に影響しない。
# 失敗時は間隔を空けて最大3回試し、尽きたらログに残して諦める。
# ApplicationJob の BatchJob 外枠（BatchRun 前提）は使わないため、
# perform を直接定義して差し替えている。
class AuditLogDynamodbJob < ApplicationJob
  queue_as :default

  MAX_ATTEMPTS = 3

  retry_on AuditLogs::DynamodbClient::Error, wait: 1.minute, attempts: MAX_ATTEMPTS do |job, error|
    Rails.logger.error("監査ログの DynamoDB 保存に失敗しました（audit_log_id=#{job.arguments.first}）: #{error.message}")
  end

  def perform(audit_log_id, client: AuditLogs::DynamodbClient.new)
    return unless client.enabled?

    audit_log = AuditLog.find_by(id: audit_log_id)
    return if audit_log.nil?

    client.put(AuditLogs::DynamodbItem.call(audit_log))
  end
end
