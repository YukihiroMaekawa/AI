# frozen_string_literal: true

require "rails_helper"
require "csv"

# ポイントレポートCSV。画面と同じ集計を section で区切って出すことを固定する。
RSpec.describe Reports::PointCsvExporter do
  before do
    PointTransaction.delete_all
    PointLot.delete_all
    Customer.update_all(point_balance: 0)
    customer = Customer.create!(code: "PR-CSV", name: "CSV顧客", point_balance: 120, point_revocation_debt: 8)
    PointLot.create!(customer: customer, source_kind: "earned",
                     granted_points: 120, remaining_points: 120,
                     expires_on: Date.new(2027, 6, 30))
    at = Time.zone.local(2026, 12, 3, 10, 0)
    PointTransaction.create!(customer: customer, kind: "earned", points: 100,
                             balance_after: 100, order_number: "ORD-PR-CSV",
                             created_at: at, updated_at: at)
    PointTransaction.create!(customer: customer, kind: "expired", points: 25,
                             balance_after: 75, created_at: at + 1.hour,
                             updated_at: at + 1.hour)
    PointTransaction.create!(customer: customer, kind: "revoked", points: 10,
                             balance_after: 65, order_number: "ORD-PR-CSV",
                             created_at: at + 2.hours, updated_at: at + 2.hours)
    PointTransaction.create!(customer: customer, kind: "revocation_restored", points: 30,
                             balance_after: 95, order_number: "ORD-PR-CSV",
                             created_at: at + 3.hours, updated_at: at + 3.hours)
  end

  it "exports summary, movement, expiry and rank sections" do
    report = Reports::PointReport.new(from: "2026-12-01", to: "2026-12-31",
                                      today: Date.new(2026, 12, 15))
    rows = CSV.parse(described_class.new(report).call, headers: true)

    expect(rows.headers).to include("section", "point_balance", "expiry_rate_percent")
    expect(rows.map { |row| row["section"] }.uniq)
      .to eq(%w[summary movement expiry rank])

    summary = rows.find { |row| row["section"] == "summary" }
    expect(summary["point_balance"]).to eq("120")
    expect(summary["customer_count"]).to eq("1")
    debt = rows.find { |row| row["key"] == "revocation_debt" }
    expect(debt["point_balance"]).to eq("8")

    movement = rows.find { |row| row["section"] == "movement" && row["key"] == "2026-12-03" }
    expect(movement["earned_points"]).to eq("100")
    expect(movement["expired_points"]).to eq("25")
    expect(movement["revoked_points"]).to eq("10")
    expect(movement["revocation_restored_points"]).to eq("30")
    expect(movement["net_change_points"]).to eq("95")
    expect(movement["expiry_rate_percent"]).to eq("19.23")

    total = rows.find { |row| row["section"] == "movement" && row["key"] == "total" }
    expect(total["label"]).to eq("合計")

    expiry = rows.find { |row| row["section"] == "expiry" }
    expect(expiry["key"]).to eq("2027-06")
    expect(expiry["point_balance"]).to eq("120")
    expect(expiry["share_percent"]).to eq("100.0")

    ranks = rows.select { |row| row["section"] == "rank" }
    expect(ranks.map { |row| row["key"] }).to eq(%w[1 2 3 4 5])
  end
end
