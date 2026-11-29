# frozen_string_literal: true

require "test_helper"

class HomeDashboardIntegrationTest < ActionDispatch::IntegrationTest
  test "dashboard renders with chart data and recent orders" do
    get root_path
    assert_response :success
    assert_match '"component":"home/index"', response.body
    assert_match '"daily_orders"', response.body
    assert_match '"status_breakdown"', response.body
    assert_match '"monthly_orders"', response.body
    assert_match '"recent_orders"', response.body
    assert_match '"orders_this_month"', response.body
  end

  test "status breakdown counts match fixtures" do
    get root_path
    body = response.body
    # fixtures: pending 1 (ord_001), shipped 1 (ord_002), cancelled 1 (ord_003), allocated 0
    assert_match '"name":"未出荷","value":1', body
    assert_match '"name":"出荷済","value":1', body
    assert_match '"name":"キャンセル","value":1', body
  end

  test "daily orders covers 14 days" do
    get root_path
    dates = response.body.scan(/"date":"\d{2}\/\d{2}","orders":\d+/)
    assert_equal 14, dates.size
  end
end
