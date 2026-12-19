# frozen_string_literal: true

require "rails_helper"

RSpec.describe Payments::ScheduleImports do
  it "creates one batch per new file and skips files already scheduled" do
    client = instance_double(Payments::ImportStorageClient, enabled?: true)
    entry = Payments::ImportStorageClient::FileEntry.new(
      object_key: "cash_on_delivery/daily.csv",
      payment_method: "cash_on_delivery"
    )
    allow(client).to receive(:files).and_return([ entry ])

    expect {
      described_class.call(client: client)
      described_class.call(client: client)
    }.to change(BatchRun, :count).by(1)

    expect(PaymentImportFile.count).to eq(1)
    expect(BatchRun.last.input).to include("file_id" => PaymentImportFile.last.id)

    failed_batch = PaymentImportFile.last.batch_run
    failed_batch.update!(status: "failed")
    expect {
      described_class.call(client: client)
    }.to change(BatchRun, :count).by(1)
    expect(PaymentImportFile.last.batch_run_id).to eq(BatchRun.last.id)
  end
end
