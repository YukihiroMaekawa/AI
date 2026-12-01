# frozen_string_literal: true

class HomeController < ApplicationController
  def index
    dashboard = DashboardStats.new
    render inertia: "home/index", props: {
      stats: dashboard.stats,
      daily_orders: dashboard.daily_orders,
      status_breakdown: dashboard.status_breakdown,
      monthly_orders: dashboard.monthly_orders,
      recent_orders: dashboard.recent_orders,
      low_stock_alerts: dashboard.low_stock_alerts
    }
  end
end
