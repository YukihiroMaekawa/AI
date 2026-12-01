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
end
