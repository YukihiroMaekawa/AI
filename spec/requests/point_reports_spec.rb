# frozen_string_literal: true

require "rails_helper"

RSpec.describe "Point reports" do
  before do
    PointTransaction.delete_all
    PointLot.delete_all
    Customer.update_all(point_balance: 0)
    customer = customers(:cus_one)
    customer.update!(point_balance: 120)
    PointLot.create!(customer: customer, source_kind: "earned",
                     granted_points: 120, remaining_points: 120,
                     expires_on: Time.zone.today.advance(months: 6))
    PointTransaction.create!(customer: customer, kind: "earned", points: 120,
                             balance_after: 120, order_number: "ORD-PR-REQ")
  end

  it "index shows liability, movements, expiry and rank distribution" do
    get point_report_path

    expect(response).to have_http_status(:success)
    expect(inertia_component).to eq("point_reports/index")
    expect(inertia_props.fetch("granularity")).to eq("day")
    expect(inertia_props.fetch("summary").fetch("liability_points")).to eq(120)
    expect(inertia_props.fetch("movement_total").fetch("earned_points")).to eq(120)
    expect(inertia_props.fetch("movement_rows").size).to eq(1)
    expect(inertia_props.fetch("expiry_rows").size).to eq(1)
    expect(inertia_props.fetch("rank_rows").size).to eq(5)
  end

  it "index switches granularity to month" do
    get point_report_path, params: { granularity: "month" }

    expect(inertia_props.fetch("granularity")).to eq("month")
    expect(inertia_prop_values("movement_rows", "key"))
      .to eq([ Time.zone.today.strftime("%Y-%m") ])
  end

  it "export downloads a CSV with all sections" do
    get export_point_report_path

    expect(response).to have_http_status(:success)
    expect(response.media_type).to eq("text/csv")
    expect(response.body.lines.first).to include("period_from,period_to,granularity,section")
    expect(response.body).to include("summary,liability,未使用残高合計,1,,120")
    expect(response.body).to include("movement,total,合計")
    expect(response.body).to include("rank,1,ランク1")
  end

  it "records audit logs for viewing and CSV export" do
    get point_report_path
    get export_point_report_path

    actions = AuditLog.where(feature: "point_reports").pluck(:action)
    expect(actions).to include("index", "export")
  end
end
