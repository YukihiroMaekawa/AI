# frozen_string_literal: true

# 倉庫全体の概況（ダッシュボードと同じ集計）
class AiAssistant::Tools::DashboardSummary < AiAssistant::Tools::Base
  def self.definition
    {
      name: "dashboard_summary",
      description: "倉庫全体の概況（商品数・在庫総数・ステータス別の注文件数・遅延件数など）",
      parameters: { type: "OBJECT", properties: {} }
    }
  end

  def call
    stats = Reports::DashboardStats.new
    {
      stats: stats.stats,
      status_breakdown: stats.status_breakdown,
      low_stock_alert_count: stats.low_stock_alerts.size,
      overdue_order_count: stats.overdue_orders.size,
      overdue_inbound_schedule_count: stats.overdue_inbound_schedules.size,
      today: Date.current.iso8601
    }
  end
end
