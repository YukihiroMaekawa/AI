# frozen_string_literal: true

# バッチ管理画面（一括処理の履歴とステータス確認）。
class BatchRunsController < ApplicationController
  def index
    batches = BatchRun.recent.limit(50).map { |batch| BatchRunSerializer.summary(batch) }
    render inertia: "batches/index", props: { batches: batches }
  end

  def show
    batch = BatchRun.find(params[:id])
    data = BatchRunSerializer.summary(batch, with_details: true)
    row_ids = data[:details].filter_map { |detail| detail["row_id"] }
    retryable_ids = PaymentImportRow.where(id: row_ids, status: "failed").pluck(:id)
    data[:details] = data[:details].map do |detail|
      detail.merge("retryable" => retryable_ids.include?(detail["row_id"]))
    end
    render inertia: "batches/show", props: { batch: data }
  end

  def retry_payment_import_row
    batch = BatchRun.find(params[:id])
    row_id = params[:row_id].to_i
    raise ActiveRecord::RecordNotFound unless batch.details.any? { |detail| detail["row_id"] == row_id }

    row = PaymentImportRow.find_by!(
      id: row_id,
      status: "failed"
    )
    retry_batch = BatchStarter.call(
      kind: "payment_csv_import",
      job: PaymentImportJob,
      input: { row_ids: [ row.id ], trigger: "manual" }
    )
    redirect_to batch_run_path(retry_batch), notice: "入金データの再取り込みを開始しました"
  end
end
