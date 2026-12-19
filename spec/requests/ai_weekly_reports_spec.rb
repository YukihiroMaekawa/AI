# frozen_string_literal: true

require "rails_helper"

RSpec.describe "AI weekly reports" do
  around do |example|
    original_key = ENV["GEMINI_API_KEY"]
    example.run
  ensure
    original_key ? ENV["GEMINI_API_KEY"] = original_key : ENV.delete("GEMINI_API_KEY")
  end

  def create_report
    AiWeeklyReport.create!(
      period_start: Date.new(2026, 12, 7), period_end: Date.new(2026, 12, 13),
      summary: "週次要約です",
      metrics: {
        "sales" => { "amount_including_tax" => 1100, "amount_change_percent" => 0.0 },
        "inventory" => { "total_quantity" => 5, "low_stock_count" => 1 },
        "inquiries" => { "received_count" => 1, "completed_count" => 1 }
      },
      model: "gemini-test", generated_at: Time.zone.local(2026, 12, 14, 8, 0, 0)
    )
  end

  it "index shows the latest report and metric cards without an API key" do
    ENV.delete("GEMINI_API_KEY")
    report = create_report

    get ai_weekly_reports_path

    expect(response).to have_http_status(:success)
    expect(inertia_component).to eq("ai_weekly_reports/index")
    expect(inertia_props.fetch("enabled")).to be(false)
    expect(inertia_props.dig("report", "id")).to eq(report.id)
    expect(inertia_props.dig("report", "summary")).to eq("週次要約です")
    expect(inertia_props.dig("report", "metric_cards").map { |card| card["label"] })
      .to include("売上（税込）", "現在庫", "問い合わせ受付")
    expect(AuditLog.where(feature: "ai_weekly_reports", action: "index")).to exist
  end

  it "create does not generate a report without an API key" do
    ENV.delete("GEMINI_API_KEY")

    expect { post ai_weekly_reports_path }.not_to change(AiWeeklyReport, :count)
    expect(response).to redirect_to(ai_weekly_reports_path)
    follow_redirect!
    expect(inertia_flash.fetch("alert")).to include("GEMINI_API_KEY")
  end

  it "create generates the previous week report through the generator" do
    ENV["GEMINI_API_KEY"] = "test-key"
    report = create_report
    allow(AiAssistant::WeeklyReportGenerator).to receive(:call).and_return(report)

    post ai_weekly_reports_path

    expect(response).to redirect_to(ai_weekly_reports_path(report_id: report.id))
    expect(AiAssistant::WeeklyReportGenerator).to have_received(:call)
  end

  it "requires read permission to view and create permission to generate" do
    sign_in_as(create_user_with_screens(%w[ai_weekly_reports], email: "ai-report-read@example.com",
                                        role_name: "AIレポート参照", operations: %w[read]))

    get ai_weekly_reports_path
    expect(response).to have_http_status(:success)

    post ai_weekly_reports_path
    expect(response).to have_http_status(:forbidden)
  end

  it "does not show the screen without its permission" do
    sign_in_as(create_user_with_screens(%w[ai_assistant], email: "ai-report-none@example.com",
                                        role_name: "AIチャットのみ"))

    get ai_weekly_reports_path

    expect(response).to have_http_status(:forbidden)
  end
end
