# frozen_string_literal: true

# バッチ管理画面（一括処理の履歴とステータス確認）。
class BatchRunsController < ApplicationController
  def index
    batches = BatchRun.recent.limit(50).map { |batch| serialize(batch) }
    render inertia: "batches/index", props: { batches: batches }
  end

  def show
    batch = BatchRun.find(params[:id])
    render inertia: "batches/show", props: { batch: serialize(batch, with_details: true) }
  end

  private

  def serialize(batch, with_details: false)
    data = {
      id: batch.id,
      kind: batch.kind,
      kind_label: batch.kind_label,
      status: batch.status,
      status_label: batch.status_label,
      running: batch.running?,
      total_count: batch.total_count,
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
