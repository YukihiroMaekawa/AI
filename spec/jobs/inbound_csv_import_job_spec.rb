# frozen_string_literal: true

require "rails_helper"

RSpec.describe InboundCsvImportJob do
  it "imports inbound schedules from the payload and records counts on the batch" do
    csv = File.read(Rails.root.join("spec/fixtures/files/inbound_schedules.csv"))
    batch = BatchRun.create!(kind: "inbound_csv_import", total_count: 7, payload: csv)

    expect {
      InboundCsvImportJob.perform_now(batch.id)
    }.to change { InboundSchedule.count }.by(2)

    batch.reload
    expect(batch.status).to eq("completed")
    expect(batch.success_count).to eq(2)
    expect(batch.failure_count).to eq(5)
    expect(batch.details.any? { |d| d["reason"].to_s.include?("商品コードが存在しません") }).to be_truthy
  end
end
