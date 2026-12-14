# frozen_string_literal: true

# 監査ログ画面の表示用ハッシュ組み立て。
# ラベル解決（経路・機能・操作・項目名）と変更前後の整形をここに集約し、
# フロントは受け取った値を表示するだけにする。
class AuditLogSerializer
  def self.summary(log)
    {
      id: log.id,
      occurred_at: format_time(log.created_at),
      channel: log.channel,
      channel_label: log.channel_label,
      feature: log.feature,
      feature_label: log.feature_label,
      action: log.action,
      action_label: log.action_label,
      subject_label: log.subject_label,
      ip_address: log.ip_address,
      user_label: log.user_label,
      result_label: log.result_label,
      result_color: log.result == "success" ? "teal" : "red",
      status_code: log.status_code,
      changes: changes_for(log),
      batch_run_id: log.details["batch_run_id"],
      error: log.details["error"]
    }
  end

  # 変更前後の値を表示用の配列にする（項目ラベルつき）
  def self.changes_for(log)
    log.field_changes.map do |field, (before, after)|
      {
        field: field,
        field_label: AuditLog::FIELD_LABELS[field] || field,
        before: before,
        after: after
      }
    end
  end

  def self.format_time(time)
    time&.in_time_zone&.strftime("%Y/%m/%d %H:%M:%S")
  end
  private_class_method :format_time
end
