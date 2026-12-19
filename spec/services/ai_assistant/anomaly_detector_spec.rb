# frozen_string_literal: true

require "rails_helper"

RSpec.describe AiAssistant::AnomalyDetector do
  let(:admin) { ai_admin }
  let(:reference_time) { Time.zone.local(2026, 12, 19, 12, 0, 0) }

  def detect(user: admin)
    described_class.call(user: user, reference_time: reference_time)
  end

  def create_payment_failure(at:, message: "カードが拒否されました")
    order = create_order_with_line(
      order_number: "ORD-#{SecureRandom.hex(4)}",
      product: create_product(code: "P#{SecureRandom.hex(3)}"),
      quantity: 1
    )
    history = order.card_payment_histories.create!(
      kind: "charge", status: "failed", amount: 1_000, message: message
    )
    history.update_columns(created_at: at, updated_at: at)
    history
  end

  it "detects a surge in payment failures with a breakdown" do
    3.times { create_payment_failure(at: reference_time - 1.day) }
    create_payment_failure(at: reference_time - 10.days)

    anomaly = detect.find { |entry| entry[:kind] == "payment_failures" }

    expect(anomaly).to include(recent_count: 3, previous_count: 1)
    expect(anomaly[:breakdown]).to eq([ { label: "カードが拒否されました", count: 3 } ])
  end

  it "does not detect when the recent count is below the minimum" do
    2.times { create_payment_failure(at: reference_time - 1.day) }

    expect(detect.map { |entry| entry[:kind] }).not_to include("payment_failures")
  end

  it "does not detect when growth is below the ratio" do
    3.times { create_payment_failure(at: reference_time - 1.day) }
    2.times { create_payment_failure(at: reference_time - 10.days) }

    expect(detect.map { |entry| entry[:kind] }).not_to include("payment_failures")
  end

  it "hides anomalies for screens the user cannot access" do
    3.times { create_payment_failure(at: reference_time - 1.day) }
    user = ai_user_with_screens([])

    expect(detect(user: user)).to be_empty
  end

  it "detects a surge in inquiries by category" do
    4.times do
      inquiry = Inquiry.create!(subject: "件名", customer_name: "顧客",
                                category: "delivery")
      inquiry.update_columns(created_at: reference_time - 2.days)
    end

    anomaly = detect.find { |entry| entry[:kind] == "inquiries" }

    expect(anomaly).to include(recent_count: 4, previous_count: 0)
    expect(anomaly[:breakdown]).to eq([ { label: "配送について", count: 4 } ])
  end

  it "detects a surge in shortage count between simulation runs" do
    batch = BatchRun.create!(kind: "shortage_simulation", status: "completed")
    ShortageSimulationRun.create!(
      batch_run: batch, trigger: "auto", shortage_count: 1,
      executed_at: reference_time - 1.day
    )
    latest_batch = BatchRun.create!(kind: "shortage_simulation", status: "completed")
    latest = ShortageSimulationRun.create!(
      batch_run: latest_batch, trigger: "auto", shortage_count: 3,
      executed_at: reference_time - 1.hour
    )
    3.times do |index|
      latest.results.create!(
        order_number: "ORD-S#{index}", delivery_date: Date.new(2026, 12, 20),
        status: "shortage",
        shortages: [ { "sales_code" => "0001-1", "product_name" => "洋服" } ]
      )
    end

    anomaly = detect.find { |entry| entry[:kind] == "shortage" }

    expect(anomaly).to include(recent_count: 3, previous_count: 1)
    expect(anomaly[:breakdown]).to eq([ { label: "洋服", count: 3 } ])
  end
end
