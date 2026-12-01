# frozen_string_literal: true

# 入庫予定の基本情報を各画面共通の形に整える。
class InboundScheduleSerializer
  def initialize(schedule)
    @schedule = schedule
  end

  def base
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
      editable: @schedule.editable?
    }
  end

  # 入庫予定明細（商品ラベルと個数）
  def lines
    @schedule.inbound_schedule_lines.map { |line|
      { product_label: line.product.label, quantity: line.quantity }
    }
  end

  # base に明細を加えた形（入庫予定一覧で使う）
  def with_lines
    base.merge(lines: lines)
  end

  private

  # 一覧表示用の商品サマリー（先頭明細のラベル＋他N件）
  def product_summary_label
    lines = @schedule.inbound_schedule_lines
    return "" if lines.empty?

    "#{lines.first.product.label}#{lines.size > 1 ? " 他#{lines.size - 1}件" : ''}"
  end
end
