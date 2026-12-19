# frozen_string_literal: true

# バッチ管理画面とリアルタイム配信（Action Cable）で共用する表示用ハッシュ。
# 画面の初期表示と配信ペイロードの形をそろえ、フロントは同じ形で受け取る。
class BatchRunSerializer
  def self.summary(batch, with_details: false)
    data = {
      id: batch.id,
      kind: batch.kind,
      kind_label: batch.kind_label,
      status: batch.status,
      status_label: batch.status_label,
      running: batch.running?,
      total_count: batch.total_count,
      total_count_label: batch.total_count_label,
      success_count: batch.success_count,
      failure_count: batch.failure_count,
      error_message: batch.error_message,
      created_at: batch.created_at&.iso8601,
      started_at: batch.started_at&.iso8601,
      finished_at: batch.finished_at&.iso8601,
      duration_seconds: batch.duration_seconds
    }
    data[:details] = batch.details || [] if with_details
    data
  end
end
