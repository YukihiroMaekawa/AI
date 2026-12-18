# frozen_string_literal: true

require "rails_helper"

# ポイント負債・利用状況レポート（Reports::PointReport）。
# お金に準ずる残高・台帳集計のため、種別×期間境界×期限×ランクの
# 組み合わせを実DBの状態で固定する（C2）。
RSpec.describe Reports::PointReport do
  let(:today) { Date.new(2026, 12, 15) }
  let!(:customer_a) { create_customer("PR-A", balance: 300) }
  let!(:customer_b) { create_customer("PR-B", balance: 200) }
  let!(:customer_c) { create_customer("PR-C", balance: 0) }

  def create_customer(code, balance:)
    Customer.create!(code: code, name: "顧客#{code}", point_balance: balance)
  end

  def create_lot(customer:, points:, expires_on:, source_kind: "earned")
    PointLot.create!(
      customer: customer, source_kind: source_kind,
      granted_points: points, remaining_points: points, expires_on: expires_on
    )
  end

  def create_transaction(kind:, points:, at:, customer: customer_a)
    attrs = {
      customer: customer, kind: kind, points: points, balance_after: 0,
      created_at: at, updated_at: at
    }
    attrs[:order_number] = "ORD-PR-#{kind}" unless PointTransaction::ORDERLESS_KINDS.include?(kind)
    PointTransaction.create!(attrs)
  end

  def create_shipped_order(customer:, unit_price:)
    order = Order.new(
      payment_method: "credit_card",
      customer: customer, order_number: "ORD-PR-#{SecureRandom.hex(3).upcase}",
      recipient_name: "集計太郎", recipient_address: "東京都千代田区1-1-1",
      delivery_date: Date.new(2026, 12, 20), status: "shipped"
    )
    order.order_lines.build(product_variant: product_variants(:one), quantity: 1,
                            unit_price: unit_price, tax_rate: 10)
    order.save!
    order
  end

  before do
    PointTransaction.delete_all
    PointLot.delete_all
    Customer.where.not(id: [ customer_a.id, customer_b.id, customer_c.id ])
            .update_all(point_balance: 0)

    create_lot(customer: customer_a, points: 100, expires_on: Date.new(2027, 1, 10))
    create_lot(customer: customer_a, points: 200, expires_on: Date.new(2027, 2, 28),
               source_kind: "manual_increase")
    create_lot(customer: customer_b, points: 200, expires_on: Date.new(2026, 12, 1),
               source_kind: "refunded")

    # 期間外（11/30 23:30 JST）と期間境界（12/1 00:30 JST）。
    # 台帳日時はUTC保存のため、業務日付で区切れることもあわせて確認する
    create_transaction(kind: "earned", points: 999,
                       at: Time.zone.local(2026, 11, 30, 23, 30))
    dec1 = Time.zone.local(2026, 12, 1, 0, 30)
    create_transaction(kind: "earned", points: 100, at: dec1)
    create_transaction(kind: "redeemed", points: 30, at: dec1 + 1.hour)
    create_transaction(kind: "refunded", points: 10, at: dec1 + 2.hours)
    create_transaction(kind: "expired", points: 20, at: dec1 + 3.hours)
    create_transaction(kind: "manual_increase", points: 50, at: dec1 + 4.hours)
    create_transaction(kind: "manual_decrease", points: 5, at: dec1 + 5.hours)
    create_transaction(kind: "revoked", points: 15, at: dec1 + 6.hours)
    create_transaction(kind: "revocation_restored", points: 25, at: dec1 + 7.hours)
    # 増加が無く失効だけの日（失効率は定まらない）
    create_transaction(kind: "expired", points: 10,
                       at: Time.zone.local(2026, 12, 2, 12, 0), customer: customer_b)
    create_transaction(kind: "earned", points: 40,
                       at: Time.zone.local(2027, 1, 5, 12, 0), customer: customer_b)
  end

  it "defaults to the current month and day granularity" do
    report = described_class.new(today: today)

    expect(report.from).to eq(Date.new(2026, 12, 1))
    expect(report.to).to eq(today)
    expect(report.granularity).to eq("day")
  end

  it "normalizes invalid granularity and reversed period" do
    report = described_class.new(from: "2026-12-31", to: "2026-12-01",
                                 granularity: "year", today: today)

    expect(report.from).to eq(Date.new(2026, 12, 1))
    expect(report.to).to eq(Date.new(2026, 12, 31))
    expect(report.granularity).to eq("day")
  end

  it "summarizes current liability, expiring soon and overdue points" do
    customer_a.update!(point_revocation_debt: 12)
    summary = described_class.new(today: today).summary

    expect(summary.liability_points).to eq(500)
    expect(summary.customers_with_balance).to eq(2)
    expect(summary.total_customers).to eq(5)
    expect(summary.lot_remaining_points).to eq(500)
    expect(summary.discrepancy_points).to eq(0)
    expect(summary.has_discrepancy).to be(false)
    expect(summary.expiring_soon_points).to eq(100)
    expect(summary.overdue_points).to eq(200)
    expect(summary.revocation_debt_points).to eq(12)
  end

  it "reports the discrepancy between customer balances and lot remainders" do
    customer_a.update!(point_balance: 307)

    summary = described_class.new(today: today).summary

    expect(summary.liability_points).to eq(507)
    expect(summary.discrepancy_points).to eq(7)
    expect(summary.has_discrepancy).to be(true)
  end

  context "movement by day" do
    let(:report) do
      described_class.new(from: "2026-12-01", to: "2026-12-31", today: today)
    end

    it "lists one row per day with movements in the period" do
      expect(report.movement_rows.map(&:key)).to eq(%w[2026-12-01 2026-12-02])
      expect(report.movement_rows.first.label).to eq("2026/12/01")
    end

    it "breaks the day down by transaction kind" do
      first = report.movement_rows.first

      expect(first.earned_points).to eq(100)
      expect(first.redeemed_points).to eq(30)
      expect(first.refunded_points).to eq(10)
      expect(first.expired_points).to eq(20)
      expect(first.manual_increase_points).to eq(50)
      expect(first.manual_decrease_points).to eq(5)
      expect(first.revoked_points).to eq(15)
      expect(first.revocation_restored_points).to eq(25)
    end

    it "calculates manual net, net change and expiry rate for the day" do
      first = report.movement_rows.first

      expect(first.manual_net_points).to eq(45)
      expect(first.net_change_points).to eq(115)
      # 失効20 ÷ 増加（付与100＋返還10＋手動追加50＋付与取消の復元25）≒ 10.81%
      expect(first.expiry_rate_percent).to eq(10.81)
    end

    it "leaves the expiry rate undefined when there is no increase" do
      second = report.movement_rows.second

      expect(second.expired_points).to eq(10)
      expect(second.net_change_points).to eq(-10)
      expect(second.expiry_rate_percent).to be_nil
    end

    it "totals movements across the period" do
      total = report.movement_total

      expect(total.label).to eq("合計")
      expect(total.earned_points).to eq(100)
      expect(total.expired_points).to eq(30)
      expect(total.net_change_points).to eq(105)
      expect(total.expiry_rate_percent).to eq(16.22)
    end
  end

  it "groups movements by month across the year boundary" do
    report = described_class.new(from: "2026-12-01", to: "2027-01-31",
                                 granularity: "month", today: today)

    rows = report.movement_rows
    expect(rows.map(&:key)).to eq(%w[2026-12 2027-01])
    expect(rows.map(&:label)).to eq(%w[2026年12月 2027年1月])
    expect(rows.map(&:earned_points)).to eq([ 100, 40 ])
  end

  it "returns zero total and no movement rows for an empty period" do
    report = described_class.new(from: "2026-10-01", to: "2026-10-31", today: today)

    expect(report.movement_rows).to be_empty
    expect(report.movement_total.net_change_points).to eq(0)
    expect(report.movement_total.expiry_rate_percent).to be_nil
  end

  it "groups remaining points by expiry month with shares" do
    rows = described_class.new(today: today).expiry_rows

    expect(rows.map(&:key)).to eq(%w[2026-12 2027-01 2027-02])
    expect(rows.map(&:points)).to eq([ 200, 100, 200 ])
    expect(rows.map(&:share_percent)).to eq([ 40.0, 20.0, 40.0 ])
    expect(rows.map(&:customer_count)).to eq([ 1, 1, 1 ])
    expect(rows.map(&:lot_count)).to eq([ 1, 1, 1 ])
  end

  it "distributes customers and balances by current rank" do
    create_shipped_order(customer: customer_a, unit_price: 100_000) # 税込110,000円でランク2
    create_shipped_order(customer: customer_b, unit_price: 1_000_000) # 税込110万円でランク5

    rows = described_class.new(today: today).rank_rows

    expect(rows.map(&:rank)).to eq([ 1, 2, 3, 4, 5 ])
    # ランク1は fixtures 2件＋customer_c、残高は0に寄せてある
    expect(rows[0].customer_count).to eq(3)
    expect(rows[0].customer_share_percent).to eq(60.0)
    expect(rows[0].point_balance).to eq(0)
    expect(rows[1].customer_count).to eq(1)
    expect(rows[1].point_balance).to eq(300)
    expect(rows[1].share_percent).to eq(60.0)
    expect(rows[2].customer_count).to eq(0)
    expect(rows[4].customer_count).to eq(1)
    expect(rows[4].point_balance).to eq(200)
    expect(rows[4].share_percent).to eq(40.0)
  end
end
