# frozen_string_literal: true

# 需要予測画面の行データを表示用に整形する。
class DemandForecastSerializer
  def self.row(row)
    {
      sku: row.product_variant.sku,
      product_name: row.product_variant.product_name,
      color: row.product_variant.color,
      size: row.product_variant.size,
      current_stock: row.current_stock,
      allocatable_stock: row.allocatable_stock,
      sales_quantity: row.has_history? ? row.sales_quantity : nil,
      daily_average: row.daily_average,
      forecast_demand: row.forecast_demand,
      shortage: row.shortage,
      shortage_label: row.shortage_label,
      shortage_color: row.shortage_color,
      order_quantity: row.has_history? ? row.order_quantity : nil,
      has_history: row.has_history?,
      daily_history: row.daily_history.map { |day| { date: day.date.iso8601, quantity: day.quantity } },
      weekly_history: row.weekly_history.map { |week| { label: week.label, quantity: week.quantity } }
    }
  end
end
