# frozen_string_literal: true

require "test_helper"

class DashboardStatsTest < ActiveSupport::TestCase
  setup do
    @dashboard = DashboardStats.new
  end

  test "stats counts fixtures" do
    stats = @dashboard.stats
    assert_equal Product.count, stats[:products]
    assert_equal 1, stats[:pending_orders]
    assert_equal 1, stats[:shipped_orders]
    assert_equal 0, stats[:allocated_orders]
    assert_equal Stock.sum(:quantity), stats[:stock_quantity]
  end

  test "daily_orders covers 14 days ending today" do
    daily = @dashboard.daily_orders
    assert_equal 14, daily.size
    assert_equal Time.zone.today.strftime("%m/%d"), daily.last[:date]
    assert daily.all? { |d| d[:orders].is_a?(Integer) && d[:orders] >= 0 }
  end

  test "status_breakdown has one entry per status with fixture counts" do
    breakdown = @dashboard.status_breakdown
    assert_equal Order::STATUSES.size, breakdown.size
    by_name = breakdown.index_by { |item| item[:name] }
    assert_equal 1, by_name["未出荷"][:value]
    assert_equal 1, by_name["出荷済"][:value]
    assert_equal 1, by_name["キャンセル"][:value]
    assert_equal 0, by_name["引当済"][:value]
  end

  test "monthly_orders covers 6 months" do
    monthly = @dashboard.monthly_orders
    assert_equal 6, monthly.size
    december = monthly.find { |m| m[:month] == "2026/12" }
    assert_equal 3, december[:orders]
  end

  test "recent_orders returns fixture orders with product labels" do
    recent = @dashboard.recent_orders
    assert_equal 3, recent.size
    assert_equal %w[ORD-2026-001 ORD-2026-002 ORD-2026-003],
                 recent.map { |o| o[:order_number] }.sort
    assert recent.all? { |o| o[:product_label].present? && o[:status_label].present? }
  end
end
