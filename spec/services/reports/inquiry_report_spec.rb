# frozen_string_literal: true

require "rails_helper"

# 問い合わせ分析（Reports::InquiryReport）。
# 分類×状態×注文紐付け×発言数×滞留日数の組み合わせを実DBで固定する。
RSpec.describe Reports::InquiryReport do
  let(:now) { Time.zone.local(2026, 12, 15, 12, 0, 0) }
  let(:today) { Date.new(2026, 12, 15) }

  def create_order(number:, at:)
    order = Order.new(
      payment_method: "credit_card", customer: customers(:cus_one),
      order_number: number, recipient_name: "分析太郎",
      recipient_address: "東京都千代田区1-1-1",
      delivery_date: Date.new(2026, 12, 20), status: "pending",
      created_at: at, updated_at: at
    )
    order.order_lines.build(product_variant: product_variants(:one), quantity: 1,
                            unit_price: 1000, tax_rate: 10)
    order.save!
    order
  end

  def create_inquiry(category:, status:, at:, order: nil, completed_at: nil, messages: 0)
    inquiry = Inquiry.create!(
      subject: "件名#{category}#{at.to_i}", customer_name: "山田太郎",
      category: category, status: status, order: order,
      completed_at: completed_at, created_at: at, updated_at: at
    )
    messages.times do |index|
      InquiryMessage.create!(
        inquiry: inquiry, sender_type: index.even? ? "customer" : "staff",
        body: "発言#{index}", created_at: at, updated_at: at
      )
    end
    inquiry
  end

  def build_report(**options)
    described_class.new(from: "2026-12-01", to: "2026-12-15",
                        today: today, now: now, **options)
  end

  before do
    order_a = create_order(number: "ORD-IA-A", at: Time.zone.local(2026, 12, 1, 8))
    order_b = create_order(number: "ORD-IA-B", at: Time.zone.local(2026, 12, 2, 8))
    create_order(number: "ORD-IA-C", at: Time.zone.local(2026, 12, 3, 8))

    create_inquiry(category: "delivery", status: "completed", order: order_a,
                   at: Time.zone.local(2026, 12, 1, 9),
                   completed_at: Time.zone.local(2026, 12, 2, 9), messages: 3)
    create_inquiry(category: "delivery", status: "completed", order: order_a,
                   at: Time.zone.local(2026, 12, 2, 9),
                   completed_at: Time.zone.local(2026, 12, 4, 9), messages: 1)
    create_inquiry(category: "product", status: "in_progress",
                   at: Time.zone.local(2026, 12, 2, 10), messages: 5)
    create_inquiry(category: "other", status: "unhandled",
                   at: Time.zone.local(2026, 12, 5, 12), messages: 0)
    create_inquiry(category: "delivery", status: "unhandled", order: order_b,
                   at: Time.zone.local(2026, 12, 14, 12), messages: 2)
    # 期間外の未対応。期間集計には入らず、滞留だけに現れる
    create_inquiry(category: "return_exchange", status: "unhandled",
                   at: Time.zone.local(2026, 11, 20, 12), messages: 2)
  end

  it "全体の件数・完了率・対応時間・発言数・注文との関係を集計する" do
    summary = build_report.summary

    expect(summary.total_count).to eq(5)
    expect([ summary.unhandled_count, summary.in_progress_count, summary.completed_count ])
      .to eq([ 2, 1, 2 ])
    expect(summary.completion_rate_percent).to eq(40.0)
    expect(summary.average_response_hours).to eq(36.0)
    expect(summary.median_response_hours).to eq(36.0)
    expect(summary.max_response_hours).to eq(48.0)
    expect(summary.average_message_count).to eq(2.2)
    expect(summary.order_linked_count).to eq(3)
    expect(summary.order_linked_rate_percent).to eq(60.0)
    expect(summary.distinct_order_count).to eq(2)
    expect(summary.orders_in_period_count).to eq(3)
    expect(summary.orders_with_inquiry_rate_percent).to eq(66.7)
  end

  it "分類別に件数・対応時間・注文紐付けを集計し、件数0の分類も返す" do
    rows = build_report.category_rows.index_by(&:key)

    expect(rows.keys).to eq(Inquiry::CATEGORIES.keys)
    delivery = rows.fetch("delivery")
    expect(delivery.count).to eq(3)
    expect(delivery.share_percent).to eq(60.0)
    expect(delivery.completed_count).to eq(2)
    expect(delivery.completion_rate_percent).to eq(66.7)
    expect(delivery.average_response_hours).to eq(36.0)
    expect(delivery.average_message_count).to eq(2.0)
    expect(delivery.order_linked_rate_percent).to eq(100.0)
    expect(rows.fetch("return_exchange").count).to eq(0)
    expect(rows.fetch("return_exchange").average_response_hours).to be_nil
  end

  it "受付件数の推移を日別・月別で分類内訳つきで返す" do
    day_rows = build_report.trend_rows
    expect(day_rows.map { |row| [ row.key, row.total_count ] })
      .to eq([ [ "2026-12-01", 1 ], [ "2026-12-02", 2 ],
               [ "2026-12-05", 1 ], [ "2026-12-14", 1 ] ])
    expect(day_rows[1].category_counts).to eq(
      "delivery" => 1, "product" => 1, "return_exchange" => 0, "other" => 0
    )

    month_rows = build_report(granularity: "month").trend_rows
    expect(month_rows.map { |row| [ row.key, row.label, row.total_count ] })
      .to eq([ [ "2026-12", "2026年12月", 5 ] ])
  end

  it "発言数の分布を返す" do
    rows = build_report.message_rows.index_by(&:key)

    expect(rows.transform_values(&:count))
      .to eq("0" => 1, "1" => 1, "2" => 1, "3" => 1, "4" => 0, "5_plus" => 1)
    expect(rows.fetch("5_plus").share_percent).to eq(20.0)
  end

  it "未対応の滞留は期間によらず現在の状態で集計する" do
    report = build_report
    summary = report.summary

    expect(summary.current_unhandled_count).to eq(3)
    expect(summary.stale_over_alert_count).to eq(2)
    expect(summary.average_unhandled_age_days).to eq(12.0)
    expect(summary.oldest_unhandled_age_days).to eq(25.0)
    expect(report.stale_rows.index_by(&:key).transform_values(&:count))
      .to eq("0_1" => 1, "2_3" => 0, "4_7" => 0, "8_14" => 1,
             "15_30" => 1, "31_plus" => 0)
    expect(report.oldest_rows.map(&:age_days)).to eq([ 25, 10, 1 ])
    expect(report.oldest_rows.first.category_label).to eq("返品・交換")
  end

  it "期間が逆転していれば入れ替え、不正な粒度は日別に寄せる" do
    report = described_class.new(from: "2026-12-15", to: "2026-12-01",
                                 granularity: "week", today: today, now: now)

    expect([ report.from, report.to, report.granularity ])
      .to eq([ Date.new(2026, 12, 1), Date.new(2026, 12, 15), "day" ])
  end
end

RSpec.describe Reports::InquiryReport, "問い合わせが無い期間" do
  it "0件として集計し、対応時間は nil になる" do
    report = described_class.new(from: "2025-01-01", to: "2025-01-31",
                                 today: Date.new(2025, 1, 31),
                                 now: Time.zone.local(2025, 1, 31, 12))

    expect(report.summary.total_count).to eq(0)
    expect(report.summary.average_response_hours).to be_nil
    expect(report.category_rows.map(&:count)).to eq([ 0, 0, 0, 0 ])
    expect(report.trend_rows).to eq([])
    expect(report.message_rows.map(&:count)).to all(eq(0))
  end
end
