# frozen_string_literal: true

# バッチ管理画面（一括処理の履歴とステータス確認）。
class BatchRunsController < ApplicationController
  def index
    batches = BatchRun.recent.limit(50).map { |batch| BatchRunSerializer.summary(batch) }
    render inertia: "batches/index", props: { batches: batches }
  end

  def show
    batch = BatchRun.find(params[:id])
    render inertia: "batches/show", props: { batch: BatchRunSerializer.summary(batch, with_details: true) }
  end
end
