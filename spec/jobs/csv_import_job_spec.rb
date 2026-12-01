# frozen_string_literal: true

require "rails_helper"

RSpec.describe CsvImportJob do
  it "imports orders from the payload and records counts on the batch" do
    csv = File.read(Rails.root.join("spec/fixtures/files/orders.csv"))
    batch = BatchRun.create!(kind: "csv_import", total_count: 5, payload: csv)

    expect {
      CsvImportJob.perform_now(batch.id)
    }.to change { Order.count }.by(2)

    batch.reload
    expect(batch.status).to eq("completed")
    expect(batch.success_count).to eq(2)
    expect(batch.failure_count).to eq(3)
    expect(batch.details.any? { |d| d["reason"].to_s.include?("商品コードが存在しません") }).to be_truthy
  end
end
