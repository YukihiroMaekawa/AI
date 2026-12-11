# frozen_string_literal: true

# 伝票出力一覧画面（業務メニュー、US-13）。
# 箱割り番号（PackingRun）ごとに伝票数・出力状態を表示し、
# 番号単位の個別出力と、複数番号の一括出力をバッチで開始する。
class SlipExportsController < ApplicationController
  def index
    runs, pagination = paginate(
      PackingRun.includes(shipment_boxes: [ :order,
                                             { items: { allocation: { order_line: :order } } } ]).recent
    )
    render inertia: "slip_exports/index",
           props: { runs: runs.map { |run| serialize(run) }, pagination: pagination }
  end

  # 個別出力（箱割り番号1つをバッチで出力する）
  def export
    run = PackingRun.find(params[:id])
    if run.exported?
      redirect_to slip_exports_path, inertia: { errors: { base: "箱割り番号 #{run.id} は出力済みです" } }
      return
    end

    batch = BatchStarter.start!(
      kind: "slip_export", job: SlipExportJob,
      total_count: 1,
      input: { packing_run_ids: [ run.id ] }
    )
    redirect_to batch_run_path(batch), notice: "伝票出力をバッチで開始しました"
  end

  # 一括出力（未出力の箱割り番号だけを対象にする）
  def bulk_export
    ids = Array(params[:packing_run_ids]).map(&:to_i)
    runs = PackingRun.unexported.where(id: ids)
    if runs.empty?
      redirect_to slip_exports_path, inertia: { errors: { base: "出力対象が選択されていません" } }
      return
    end

    batch = BatchStarter.start!(
      kind: "slip_export", job: SlipExportJob,
      total_count: runs.size,
      input: { packing_run_ids: runs.ids }
    )
    redirect_to batch_run_path(batch), notice: "伝票の一括出力をバッチで開始しました"
  end

  private

  def serialize(run)
    {
      id: run.id,
      boxes_count: run.boxes_count,
      orders_count: run.orders_count,
      packed_at: run.created_at&.iso8601,
      exported: run.exported?,
      exportable: !run.exported?,
      exported_at: run.exported_at&.iso8601
    }
  end
end
