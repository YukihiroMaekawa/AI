# frozen_string_literal: true

require "rails_helper"

RSpec.describe "Inquiry reports" do
  around do |example|
    original_key = ENV["GEMINI_API_KEY"]
    ENV.delete("GEMINI_API_KEY")
    example.run
  ensure
    original_key ? ENV["GEMINI_API_KEY"] = original_key : ENV.delete("GEMINI_API_KEY")
  end

  before do
    inquiry = Inquiry.create!(
      subject: "荷物が届きません", customer_name: "山田太郎", category: "delivery"
    )
    InquiryMessage.create!(inquiry: inquiry, sender_type: "customer", body: "届きません")
  end

  it "index shows summary, category, trend, message and stale sections" do
    client = instance_double(AiAssistant::GeminiClient, enabled?: false)
    allow(AiAssistant::GeminiClient).to receive(:new).and_return(client)

    get inquiry_report_path

    expect(response).to have_http_status(:success)
    expect(inertia_component).to eq("inquiry_reports/index")
    expect(inertia_props.fetch("summary").fetch("total_count")).to eq(1)
    expect(inertia_props.fetch("category_rows").size).to eq(4)
    expect(inertia_props.fetch("trend_rows").size).to eq(1)
    expect(inertia_props.fetch("message_rows").size).to eq(6)
    expect(inertia_props.fetch("stale_rows").size).to eq(6)
    expect(inertia_props.fetch("oldest_rows").size).to eq(1)
    expect(inertia_props.dig("theme_analysis", "enabled")).to be(false)
    expect(inertia_props.dig("theme_analysis", "themes")).to eq([])
  end

  it "shows server-aggregated AI themes, trends and improvement suggestions" do
    client = instance_double(AiAssistant::GeminiClient, enabled?: true)
    allow(AiAssistant::GeminiClient).to receive(:new).and_return(client)
    allow(client).to receive(:generate_content).and_return(
      {
        "candidates" => [ {
          "content" => { "parts" => [ {
            "text" => JSON.generate(
              themes: [ { name: "配送遅延", inquiry_indexes: [ 1 ] } ],
              suggestions: [ "配送状況の案内を改善する" ]
            )
          } ] }
        } ]
      }
    )

    get inquiry_report_path

    expect(response).to have_http_status(:success)
    expect(inertia_props.dig("theme_analysis", "analyzed_count")).to eq(1)
    expect(inertia_props.dig("theme_analysis", "themes"))
      .to eq([ { "name" => "配送遅延", "count" => 1 } ])
    expect(inertia_props.dig("theme_analysis", "trend_rows").first)
      .to include("theme_counts" => { "配送遅延" => 1 })
    expect(inertia_props.dig("theme_analysis", "suggestions"))
      .to eq([ "配送状況の案内を改善する" ])
  end

  it "skips AI analysis for partial requests that do not request the analysis prop" do
    client = instance_double(AiAssistant::GeminiClient, enabled?: true)
    allow(AiAssistant::GeminiClient).to receive(:new).and_return(client)
    expect(client).not_to receive(:generate_content)

    get inquiry_report_path,
        headers: {
          "X-Inertia" => "true",
          "X-Inertia-Version" => InertiaRails.configuration.version,
          "X-Inertia-Partial-Component" => "inquiry_reports/index",
          "X-Inertia-Partial-Data" => "trend_rows,pagination"
        }

    expect(response).to have_http_status(:success)
    expect(JSON.parse(response.body).fetch("props")).not_to have_key("theme_analysis")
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

  it "requires read permission on the inquiry reports screen" do
    sign_in_as(create_user_with_screens([], email: "inquiry-report-denied@example.com",
                                        role_name: "問い合わせ分析なし"))

    get inquiry_report_path

    expect(response).to have_http_status(:forbidden)
  end
end
