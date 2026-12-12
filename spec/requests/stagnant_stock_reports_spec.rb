# frozen_string_literal: true

require "rails_helper"

RSpec.describe "Stagnant stock reports" do
  # 出荷実績がなく、登録から100日経った在庫ありの商品（滞留対象）
  def create_stagnant_product(code: "ST-REQ")
    data = create_stocked_product(code: code, quantity: 10)
    data[:product].update_columns(created_at: 100.days.ago)
    data[:product]
  end

  it "index shows stagnant products with the default threshold" do
    product = create_stagnant_product

    get stagnant_stock_report_path

    expect(response).to have_http_status(:success)
    expect(inertia_component).to eq("stagnant_stock_reports/index")
    expect(inertia_props.fetch("threshold_days")).to eq(30)
    row = inertia_props.fetch("rows").find { |entry| entry["product_code"] == product.code }
    expect(row.fetch("total_quantity")).to eq(10)
    expect(row.fetch("last_shipped_on")).to be_nil
    expect(row.fetch("stagnant_days")).to eq(100)
  end

  it "index switches the threshold" do
    product = create_stagnant_product

    get stagnant_stock_report_path, params: { threshold_days: 90 }
    expect(inertia_props.fetch("threshold_days")).to eq(90)
    expect(inertia_prop_values("rows", "product_code")).to include(product.code)
  end

  it "export downloads a CSV of stagnant products" do
    product = create_stagnant_product

    get export_stagnant_stock_report_path, params: { threshold_days: 60 }

    expect(response).to have_http_status(:success)
    expect(response.media_type).to eq("text/csv")
    lines = response.body.lines
    expect(lines.first).to include("product_code,product_name,threshold_days")
    expect(response.body).to include("#{product.code},#{product.name},60,10,10,実績なし,100")
  end

  it "records audit logs for viewing and CSV export" do
    get stagnant_stock_report_path
    get export_stagnant_stock_report_path

    actions = AuditLog.where(feature: "stagnant_stock_reports").pluck(:action)
    expect(actions).to include("index", "export")
  end
end
