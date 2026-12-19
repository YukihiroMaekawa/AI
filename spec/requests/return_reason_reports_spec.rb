# frozen_string_literal: true

require "rails_helper"

RSpec.describe "Return reason reports" do
  it "shows period totals and reason rows" do
    get return_reason_report_path, params: { from: "2026-12-01", to: "2026-12-31" }

    expect(response).to have_http_status(:success)
    expect(inertia_component).to eq("return_reason_reports/index")
    expect(inertia_props.fetch("from")).to eq("2026-12-01")
    expect(inertia_props.fetch("summary")).to eq(
      "return_count" => 0, "amount_including_tax" => 0
    )
    expect(inertia_prop_values("reason_rows", "key")).to include("defective", "customer")
  end

  it "exports reason and product sections to CSV and records audit logs" do
    get return_reason_report_path
    get export_return_reason_report_path,
        params: { from: "2026-12-01", to: "2026-12-31" }

    expect(response).to have_http_status(:success)
    expect(response.media_type).to eq("text/csv")
    expect(response.body.lines.first)
      .to include("period_from,period_to,section,key,label,sku,count,amount_including_tax,share_percent")
    expect(response.body).to include("reason,defective,不良品")
    expect(AuditLog.where(feature: "return_reason_reports").pluck(:action))
      .to include("index", "export")
  end
end
