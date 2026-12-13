# frozen_string_literal: true

require "rails_helper"

RSpec.describe ExpiredStockJob do
  it "refreshes the expired quantities" do
    data = create_stocked_product(code: "SKU-JOB-EXP", quantity: 5)
    data[:stock].update!(expiry_date: Date.current - 1)

    ExpiredStockJob.perform_now

    expect(data[:stock].reload.expired_quantity).to eq(5)
  end

  it "is registered in the GoodJob cron schedule as a daily job" do
    cron = Rails.application.config.good_job.cron
    entry = cron[:expired_stock] || cron["expired_stock"]

    expect(entry).to be_present
    expect(entry[:class]).to eq("ExpiredStockJob")
    expect(entry[:cron]).to eq("0 3 * * *")
  end

  # 委譲検証: 再計算自体は Inventory::ExpiredStockRefresher のspecで担保し、ジョブは
  # 委譲と監査ログ記録だけを検証する
  it "delegates refresh to Inventory::ExpiredStockRefresher and records the audit log" do
    refresher_class = class_double(Inventory::ExpiredStockRefresher)
    allow(refresher_class).to receive(:call)
    allow(described_class).to receive(:refresher_class).and_return(refresher_class)

    expect { described_class.perform_now }
      .to change { AuditLog.where(channel: "batch", feature: "stocks", action: "refresh").count }
      .by(1)

    expect(refresher_class).to have_received(:call)
  end
end
