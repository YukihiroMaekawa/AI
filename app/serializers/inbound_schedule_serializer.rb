# frozen_string_literal: true

# 入庫予定の基本情報を各画面共通の形に整える。
class InboundScheduleSerializer
  include LineSummary

  def initialize(schedule)
    @schedule = schedule
  end

  def base
    overdue = @schedule.overdue?
    {
      id: @schedule.id,
      schedule_number: @schedule.schedule_number,
      product_label: product_summary_label,
      quantity: @schedule.total_quantity,
      supplier_id: @schedule.supplier_id,
      supplier_label: @schedule.supplier.label,
      supplier_name: @schedule.supplier.name,
      warehouse_id: @schedule.warehouse_id,
      warehouse_label: @schedule.warehouse.label,
      scheduled_date: @schedule.scheduled_date&.iso8601,
      status: @schedule.status,
      status_label: @schedule.status_label,
      # 編集・削除の可否はサーバー側の判定結果を渡す（フロントは表示に徹する）
      editable: @schedule.editable?,
      # 遅延の判定と日数もサーバー側（モデル）で算出して渡す
      overdue: overdue,
      days_overdue: overdue ? @schedule.days_overdue : nil,
      # 一覧から入庫確定／入庫取消の画面（行き先は同じ）へ進むためのラベル
      receiving_label: @schedule.pending? ? "入庫確定" : "入庫取消"
    }
  end

  # 入庫確定画面の明細（棚・賞味期限の選択と、入庫済みのときの実績表示用）
  def receiving_lines
    @schedule.inbound_schedule_lines.map { |line|
      { id: line.id,
        product_label: line.product_variant.sku_label,
        quantity: line.quantity,
        shelf_id: line.shelf_id,
        shelf_label: line.shelf&.full_label,
        expiry_date: line.expiry_date&.iso8601,
        received_at: line.received_at&.in_time_zone&.strftime("%Y-%m-%d %H:%M") }
    }
  end

  private

  def line_label(line)
    line.product_variant.sku_label
  end

  def line_records
    @schedule.inbound_schedule_lines
  end
end
