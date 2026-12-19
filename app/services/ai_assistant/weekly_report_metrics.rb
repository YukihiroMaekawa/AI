# frozen_string_literal: true

# AI定期レポート用の週次集計。売上・在庫・問い合わせの数値を
# サーバー側で確定させ、AIには文章化だけを任せるための材料を作る。
# 顧客名・配送先・問い合わせ本文などの個人情報は含めず、集計値と
# 商品コード・商品名だけを渡す（LLMにSQLも書かせない）。
class AiAssistant::WeeklyReportMetrics
  TOP_PRODUCT_LIMIT = 5
  LOW_STOCK_LIMIT = 10
  STALE_INQUIRY_DAYS = 7

  def self.call(period_start:, period_end:, generated_at: Time.current)
    new(period_start: period_start, period_end: period_end,
        generated_at: generated_at).call
  end

  def initialize(period_start:, period_end:, generated_at:)
    @period_start = period_start
    @period_end = period_end
    @generated_at = generated_at
  end

  def call
    {
      "period" => {
        "start" => @period_start.iso8601,
        "end" => @period_end.iso8601,
        "previous_start" => previous_period_start.iso8601,
        "previous_end" => previous_period_end.iso8601
      },
      "sales" => sales_metrics,
      "inventory" => inventory_metrics,
      "inquiries" => inquiry_metrics
    }
  end

  private

  def previous_period_start
    @period_start - 7.days
  end

  def previous_period_end
    @period_end - 7.days
  end

  def period_range
    starts_at = Time.zone.local(@period_start.year, @period_start.month, @period_start.day)
    ends_at = Time.zone.local(@period_end.year, @period_end.month, @period_end.day) + 1.day
    starts_at...ends_at
  end

  def previous_period_range
    starts_at = Time.zone.local(previous_period_start.year, previous_period_start.month,
                                previous_period_start.day)
    ends_at = Time.zone.local(previous_period_end.year, previous_period_end.month,
                              previous_period_end.day) + 1.day
    starts_at...ends_at
  end

  def sales_metrics
    report = Sales::SalesReport.new(from: @period_start, to: @period_end,
                                    group_by: "product")
    previous_report = Sales::SalesReport.new(from: previous_period_start,
                                             to: previous_period_end,
                                             group_by: "product")
    total = report.total
    previous_total = previous_report.total
    records = SalesRecord.in_period(@period_start, @period_end)

    {
      "amount_including_tax" => total.amount_including_tax,
      "sale_amount_including_tax" => total.sale_amount_including_tax,
      "return_amount_including_tax" => total.return_amount_including_tax,
      "quantity" => total.quantity,
      "order_count" => records.distinct.count(:order_number),
      "customer_count" => records.distinct.count(:customer_id),
      "previous_amount_including_tax" => previous_total.amount_including_tax,
      "amount_change" => total.amount_including_tax - previous_total.amount_including_tax,
      "amount_change_percent" => change_percent(total.amount_including_tax,
                                                previous_total.amount_including_tax),
      "top_products" => report.rows.first(TOP_PRODUCT_LIMIT).map { |row| product_row(row) }
    }
  end

  def product_row(row)
    {
      "sales_code" => row.sub_label,
      "name" => row.label,
      "quantity" => row.quantity,
      "amount_including_tax" => row.amount_including_tax
    }
  end

  def inventory_metrics
    generated_date = @generated_at.in_time_zone.to_date
    expiry_alerts = Stock.expiry_alerts(generated_date)
    expired = Stock.where(expiry_date: ...generated_date).where(quantity: 1..)

    {
      "sku_count" => Stock.where(quantity: 1..).distinct.count(:product_variant_id),
      "total_quantity" => Stock.sum(:quantity),
      "allocated_quantity" => Stock.sum(:allocated_quantity),
      "expired_quantity" => Stock.sum(:expired_quantity),
      "allocatable_quantity" => allocatable_quantity,
      "low_stock_count" => Inventory::LowStockAlerts.count,
      "low_stock_items" => low_stock_items,
      "expiry_alert_lot_count" => expiry_alerts.count,
      "expiry_alert_quantity" => expiry_alerts.sum(:quantity),
      "expired_lot_count" => expired.count,
      "expired_lot_quantity" => expired.sum(:quantity),
      "movements" => movement_metrics
    }
  end

  def allocatable_quantity
    Stock.sum(Arel.sql("GREATEST(quantity - allocated_quantity - expired_quantity, 0)"))
  end

  def low_stock_items
    Inventory::LowStockAlerts.all(limit: LOW_STOCK_LIMIT).map do |alert|
      variant = alert[:product_variant]
      {
        "sku" => variant.sku,
        "name" => variant.product_name,
        "unallocated_quantity" => alert[:unallocated_quantity],
        "low_stock_threshold" => variant.product_registry.low_stock_threshold
      }
    end
  end

  # 期間内の在庫移動台帳を種別ごとに合計する。台帳導入前の移動は
  # 記録が無いため、導入直後の週は少なめに出る（マニュアルにも明記する）
  def movement_metrics
    totals = StockMovement.where(created_at: period_range).group(:kind).sum(:quantity_delta)
    StockMovement::KINDS.to_h do |kind, label|
      [ kind, { "label" => label, "quantity_delta" => totals[kind].to_i } ]
    end
  end

  def inquiry_metrics
    received = Inquiry.where(created_at: period_range)
    completed = Inquiry.where(completed_at: period_range)
    previous_received = Inquiry.where(created_at: previous_period_range)
    previous_completed = Inquiry.where(completed_at: previous_period_range)

    {
      "received_count" => received.count,
      "previous_received_count" => previous_received.count,
      "completed_count" => completed.count,
      "previous_completed_count" => previous_completed.count,
      "current_counts_by_status" => label_counts(Inquiry::STATUSES,
                                                 Inquiry.group(:status).count),
      "received_counts_by_category" => label_counts(Inquiry::CATEGORIES,
                                                    received.group(:category).count),
      "average_completion_hours" => average_completion_hours(completed),
      "stale_unhandled_count" => stale_unhandled_count
    }
  end

  def label_counts(labels, counts)
    labels.to_h { |value, label| [ label, counts[value].to_i ] }
  end

  def average_completion_hours(scope)
    seconds = scope.average(Arel.sql("EXTRACT(EPOCH FROM (completed_at - created_at))"))
    return nil if seconds.nil?

    (seconds.to_f / 3600).round(1)
  end

  def stale_unhandled_count
    Inquiry.unhandled
           .where(created_at: ...(@generated_at - STALE_INQUIRY_DAYS.days))
           .count
  end

  def change_percent(current, previous)
    return nil if previous.zero?

    ((current - previous) * 100.0 / previous).round(1)
  end
end
