# frozen_string_literal: true

require "rails_helper"

RSpec.describe PointExpiryJob do
  around { |example| travel_to(Time.zone.local(2026, 12, 13, 12, 0, 0)) { example.run } }

  it "expires overdue point lots" do
    customer = Customer.create!(code: "CUS-JOB-EXP", name: "失効顧客",
                                point_balance: 15)
    customer.point_lots.create!(source_kind: "earned", granted_points: 10,
                                remaining_points: 10,
                                expires_on: Date.current - 1)
    customer.point_lots.create!(source_kind: "earned", granted_points: 5,
                                remaining_points: 5,
                                expires_on: Date.current + 30)

    described_class.perform_now

    expect(customer.reload.point_balance).to eq(5)
    expect(customer.point_transactions.where(kind: "expired").sole.points).to eq(10)
  end

  it "is registered in the GoodJob cron schedule as a daily job" do
    cron = Rails.application.config.good_job.cron
    entry = cron[:point_expiry] || cron["point_expiry"]

    expect(entry).to be_present
    expect(entry[:class]).to eq("PointExpiryJob")
    expect(entry[:cron]).to eq("0 2 * * *")
  end

  # 委譲検証: 失効自体は Customers::PointExpirer のspecで担保し、ジョブは
  # 委譲と監査ログ記録だけを検証する
  it "delegates expiry to Customers::PointExpirer and records the audit log" do
    expirer_class = class_double(Customers::PointExpirer)
    allow(expirer_class).to receive(:call).and_return(customers: 2, points: 30)
    allow(described_class).to receive(:expirer_class).and_return(expirer_class)

    expect { described_class.perform_now }
      .to change {
        AuditLog.where(channel: "batch", feature: "customers",
                       action: "expire_points").count
      }.by(1)

    expect(expirer_class).to have_received(:call)
    log = AuditLog.where(channel: "batch", action: "expire_points").last
    expect(log.subject_label).to eq("ポイント失効")
    expect(log.details).to eq("expired_customers" => 2, "expired_points" => 30)
  end
end
