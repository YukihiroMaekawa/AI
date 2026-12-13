# frozen_string_literal: true

# ピッキングリスト画面（伝票出力一覧の箱割り番号ごと）。
# 箱割り番号1回分の必要数量を棚×商品×ロットで集計し、棚順に表示する。
# 箱割りが取り消されて箱が残らなくなった番号は PackingRun 自体が
# 削除されるため、一覧にも出ず、直接開いても 404 になる。
class PickingListsController < ApplicationController
  before_action :set_packing_run

  def show
    builder = Shipping::PickingListBuilder.new(@packing_run)
    render inertia: "picking_lists/show", props: {
      packing_run: serialize_run(builder),
      rows: builder.rows.map { |row| serialize_row(row) }
    }
  end

  def pdf
    rows = Shipping::PickingListBuilder.new(@packing_run).rows
    send_data Shipping::PickingListPdf.new(@packing_run, rows).render,
              filename: "picking_list_#{@packing_run.id}.pdf",
              type: "application/pdf",
              disposition: "attachment"
  end

  private

  def set_packing_run
    # orders_count が同梱注文を数えるため、箱明細の先（注文）まで読み込む
    @packing_run = PackingRun.includes(
      shipment_boxes: [ :order, { items: { allocation: { order_line: :order } } } ]
    ).find(params[:id])
  end

  def serialize_run(builder)
    {
      id: @packing_run.id,
      boxes_count: @packing_run.boxes_count,
      orders_count: @packing_run.orders_count,
      total_quantity: builder.total_quantity,
      packed_at: @packing_run.created_at&.iso8601
    }
  end

  def serialize_row(row)
    row.merge(expiry_date: row[:expiry_date]&.iso8601)
  end
end
