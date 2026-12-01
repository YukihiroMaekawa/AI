# frozen_string_literal: true

require "rails_helper"

RSpec.describe "Home dashboard" do
  it "dashboard renders with chart data and recent orders" do
    get root_path
    expect(response).to have_http_status(:success)
    expect(response.body).to include('"component":"home/index"')
    expect(response.body).to include('"daily_orders"')
    expect(response.body).to include('"status_breakdown"')
    expect(response.body).to include('"monthly_orders"')
    expect(response.body).to include('"recent_orders"')
    expect(response.body).to include('"orders_this_month"')
    expect(response.body).to include('"orders_delta_percent"')
    expect(response.body).to include('"total_orders"')
  end

  it "status breakdown counts match fixtures" do
    get root_path
    body = response.body
    # fixtures: pending 1 (ord_001), shipped 1 (ord_002), cancelled 1 (ord_003), allocated 0
    expect(body).to include('"name":"未出荷","value":1')
    expect(body).to include('"name":"出荷済","value":1')
    expect(body).to include('"name":"キャンセル","value":1')
  end

  it "daily orders covers 14 days" do
    get root_path
    dates = response.body.scan(/"date":"\d{2}\/\d{2}","orders":\d+/)
    expect(dates.size).to eq(14)
  end

  it "low_stock_alerts prop is empty when nothing alerts" do
    get root_path
    expect(response.body).to include('"low_stock_alerts":[]')
  end

  it "low_stock_alerts prop lists products below their threshold" do
    create_stocked_product(code: "HD-LOW", quantity: 2, low_stock_threshold: 5)
    get root_path
    expect(response.body).to include('"low_stock_alerts":[{"product_id"')
    expect(response.body).to include('"product_label":"HD-LOW 商品HD-LOW"')
    expect(response.body).to include('"available_quantity":2,"low_stock_threshold":5')
  end
end
