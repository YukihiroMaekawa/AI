# frozen_string_literal: true

require "rails_helper"

RSpec.describe Reports::InquiryThemeAnalysis do
  let(:client) do
    instance_double(AiAssistant::GeminiClient, enabled?: true, model: "gemini-test")
  end
  let(:report) do
    Reports::InquiryReport.new(from: "2026-12-01", to: "2026-12-31",
                               granularity: "day", today: Date.new(2026, 12, 31))
  end
  let(:monthly_report) do
    Reports::InquiryReport.new(from: "2026-12-01", to: "2026-12-31",
                               granularity: "month", today: Date.new(2026, 12, 31))
  end

  def create_inquiry(at:, body:, customer_name: "山田太郎", customer_contact: "yuki@example.com")
    inquiry = Inquiry.create!(
      subject: "顧客の声分析用の件名", customer_name:, customer_contact:,
      category: "delivery", created_at: at, updated_at: at
    )
    InquiryMessage.create!(
      inquiry:, sender_type: "customer", body:, created_at: at, updated_at: at
    )
    InquiryMessage.create!(
      inquiry:, sender_type: "staff", body: "社内メモは送信しない",
      created_at: at, updated_at: at
    )
    inquiry
  end

  before do
    create_inquiry(at: Time.zone.local(2026, 12, 1, 10),
                   body: "私は山田太郎と申します。佐藤小次郎と申します。荷物が届きません。" \
                         "電話は03-1234-5678、住所は東京都千代田区1-1-1です。" \
                         "お届け先は中野区3-4-5です。担当者は伊藤さんです。" \
                         "担当者はイトウさんです。担当者はJohn Smithさんです")
    create_inquiry(at: Time.zone.local(2026, 12, 2, 10),
                   body: "配送が遅れています。郵便番号は〒100-0001です")
    allow(client).to receive(:generate_content).and_return(
      {
        "candidates" => [ {
          "content" => { "parts" => [ {
            "text" => JSON.generate(
              themes: [
                { name: "配送遅延", inquiry_indexes: [ 1, 2 ] },
                { name: "荷物未着", inquiry_indexes: [ 1 ] }
              ],
              suggestions: [ "配送状況の通知を改善する", "山田太郎様へ連絡する" ]
            )
          } ] }
        } ]
      }
    )
  end

  it "sends only anonymized customer messages and aggregates theme counts and trends" do
    result = described_class.call(report:, client:)

    expect(result.enabled).to be(true)
    expect(result.analyzed_count).to eq(2)
    expect(result.themes.map { |theme| [ theme.name, theme.count ] })
      .to eq([ [ "配送遅延", 2 ], [ "荷物未着", 1 ] ])
    expect(result.trend_rows.map { |row| [ row.key, row.theme_counts ] }).to eq(
      [
        [ "2026-12-01", { "配送遅延" => 1, "荷物未着" => 1 } ],
        [ "2026-12-02", { "配送遅延" => 1, "荷物未着" => 0 } ]
      ]
    )
    expect(result.suggestions).to eq([ "配送状況の通知を改善する", "[個人情報]様へ連絡する" ])
    expect(client).to have_received(:generate_content) do |contents:, system_instruction:, tools:|
      prompt = contents.dig(0, :parts, 0, :text)
      expect(prompt).to include("荷物が届きません", "配送が遅れています")
      expect(prompt).not_to include(
        "山田太郎", "佐藤小次郎", "伊藤", "イトウ", "John Smith",
        "yuki@example.com", "03-1234-5678", "100-0001",
        "東京都千代田区1-1-1", "中野区3-4-5", "顧客の声分析用の件名", "社内メモ"
      )
      expect(system_instruction).to include("匿名化済み")
      expect(tools).to eq([])
    end
  end

  it "fails closed and does not call Gemini without an API key" do
    disabled_client = instance_double(AiAssistant::GeminiClient, enabled?: false)
    expect(disabled_client).not_to receive(:generate_content)

    result = described_class.call(report:, client: disabled_client)

    expect(result.enabled).to be(false)
    expect(result.themes).to eq([])
  end

  it "aggregates theme trends at the requested monthly granularity" do
    result = described_class.call(report: monthly_report, client:)

    expect(result.trend_rows.map { |row| [ row.key, row.label, row.theme_counts ] })
      .to eq([ [ "2026-12", "2026年12月",
                { "配送遅延" => 2, "荷物未着" => 1 } ] ])
  end

  it "rejects an invalid Gemini response" do
    allow(client).to receive(:generate_content).and_return(
      { "candidates" => [ { "content" => { "parts" => [ { "text" => "not json" } ] } } ] }
    )

    expect { described_class.call(report:, client:) }
      .to raise_error(AiAssistant::GeminiClient::Error) { |error|
        expect(error.kind).to eq(:invalid_response)
      }
  end

  it "normalizes stored sensitive values before scrubbing message text" do
    result = Reports::InquiryTextAnonymizer.call(
      text: "ABCさんへ連絡してください。JOHN SMITHにも連絡してください",
      sensitive_values: [ "ＡＢＣ", "John Smith" ]
    )

    expect(result).to eq("[個人情報]さんへ連絡してください。[個人情報]にも連絡してください")
  end

  it "preserves complaint text following contextual labels" do
    result = Reports::InquiryTextAnonymizer.call(
      text: "担当者は対応してくれませんでした。担当者は最悪です。僕は不満です。お名前：John Smithです。"
    )

    expect(result).to eq("担当者は対応してくれませんでした。担当者は最悪です。僕は不満です。[氏名]。")
  end
end
