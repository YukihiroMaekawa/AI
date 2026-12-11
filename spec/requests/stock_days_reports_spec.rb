# frozen_string_literal: true

require "rails_helper"

RSpec.describe "Stock days reports" do
  it "index shows the report with the default period" do
    get stock_days_report_path

    expect(response).to have_http_status(:success)
    expect(response.body).to include('"component":"stock_days_reports/index"')
    expect(response.body).to include('"period_days":30')
    expect(response.body).to include(products(:one).code)
  end

  it "index switches the period" do
    get stock_days_report_path, params: { period_days: 90 }

    expect(response).to have_http_status(:success)
    expect(response.body).to include('"period_days":90')
  end

  it "export downloads a CSV with all products" do
    get export_stock_days_report_path, params: { period_days: 90 }

    expect(response).to have_http_status(:success)
    expect(response.media_type).to eq("text/csv")
    lines = response.body.lines
    expect(lines.first).to include("product_code,product_name,period_days")
    expect(response.body).to include("#{products(:one).code},#{products(:one).name},90")
    expect(response.body).to include("実績なし")
  end

  it "records audit logs for viewing and CSV export" do
    get stock_days_report_path
    get export_stock_days_report_path

    actions = AuditLog.where(feature: "stock_days_reports").pluck(:action)
    expect(actions).to include("index", "export")
  end
end
