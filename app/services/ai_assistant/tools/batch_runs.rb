# frozen_string_literal: true

# 一括処理（バッチ）の実行状況
class AiAssistant::Tools::BatchRuns < AiAssistant::Tools::Base
  def self.definition
    {
      name: "batch_runs",
      description: "一括処理（バッチ）の実行状況（待機中・処理中・失敗と直近の実行結果）",
      parameters: {
        type: "OBJECT",
        properties: {
          status: { type: "STRING", description: status_description(BatchRun::STATUSES) }
        }
      }
    }
  end

  def call
    status = args["status"]
    if (error = invalid_status_error(status, BatchRun::STATUSES))
      return error
    end

    runs = BatchRun.recent
    runs = runs.where(status: status) if status.present?
    {
      running_count: BatchRun.where(status: %w[queued processing]).count,
      failed_count: BatchRun.where(status: "failed").count,
      batch_runs: runs.limit(LIMIT).map do |run|
        {
          id: run.id,
          kind_label: run.kind_label,
          status_label: run.status_label,
          success_count: run.success_count,
          failure_count: run.failure_count,
          error_message: run.error_message,
          created_at: run.created_at.iso8601,
          finished_at: run.finished_at&.iso8601
        }
      end
    }
  end
end
