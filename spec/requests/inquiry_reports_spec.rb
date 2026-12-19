# frozen_string_literal: true

require "rails_helper"

RSpec.describe "Inquiry reports" do
  before do
    inquiry = Inquiry.create!(
      subject: "荷物が届きません", customer_name: "山田太郎", category: "delivery"
    )
    InquiryMessage.create!(inquiry: inquiry, sender_type: "customer", body: "届きません")
  end

  it "index shows summary, category, trend, message and stale sections" do
    get inquiry_report_path

    expect(response).to have_http_status(:success)
    expect(inertia_component).to eq("inquiry_reports/index")
    expect(inertia_props.fetch("summary").fetch("total_count")).to eq(1)
    expect(inertia_props.fetch("category_rows").size).to eq(4)
    expect(inertia_props.fetch("trend_rows").size).to eq(1)
    expect(inertia_props.fetch("message_rows").size).to eq(6)
    expect(inertia_props.fetch("stale_rows").size).to eq(6)
    expect(inertia_props.fetch("oldest_rows").size).to eq(1)
  end

  it "index switches granularity to month" do
    get inquiry_report_path, params: { granularity: "month" }

    expect(inertia_props.fetch("granularity")).to eq("month")
    expect(inertia_prop_values("trend_rows", "key"))
      .to eq([ Time.zone.today.strftime("%Y-%m") ])
  end

  it "export downloads a CSV with all sections" do
    get export_inquiry_report_path

    expect(response).to have_http_status(:success)
    expect(response.media_type).to eq("text/csv")
    expect(response.body.lines.first).to include("period_from,period_to,granularity,section")
    expect(response.body).to include("summary,total,全体,1")
    expect(response.body).to include("category,delivery,配送について,1")
    expect(response.body).to include("message,1,1件,1")
    expect(response.body).to include("stale,0_1,1日以内,1")
  end

  it "records audit logs for viewing and CSV export" do
    get inquiry_report_path
    get export_inquiry_report_path

    actions = AuditLog.where(feature: "inquiry_reports").pluck(:action)
    expect(actions).to include("index", "export")
  end
end
