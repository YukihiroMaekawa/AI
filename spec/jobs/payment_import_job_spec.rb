# frozen_string_literal: true

require "rails_helper"

RSpec.describe PaymentImportJob do
  let(:client) { instance_double(Payments::ImportStorageClient, read: csv) }
  let(:csv) do
    <<~CSV
      unique_key,order_number,amount,received_at
      receipt-1,ORDER-MISSING,1200,2026-12-01T10:00:00+09:00
      receipt-2,ORDER-2,2147483648,2026-12-02
      receipt-3,ORDER-3,800,2026-12-03
    CSV
  end

  before do
    allow(Payments::ImportStorageClient).to receive(:new).and_return(client)
  end

  it "imports receipt data, reconciles it, and records row errors" do
    file = PaymentImportFile.create!(
      object_key: "bank_transfer/receipts.csv",
      payment_method: "bank_transfer"
    )
    batch = BatchRun.create!(kind: "payment_csv_import", input: { file_id: file.id })

    expect { described_class.perform_now(batch.id) }.to change(PaymentReceipt, :count).by(2)

    batch.reload
    expect(batch.status).to eq("completed")
    expect(batch.total_count).to eq(3)
    expect(batch.success_count).to eq(2)
    expect(batch.failure_count).to eq(1)
    failed_detail = batch.details.find { |detail| !detail["ok"] }
    expect(failed_detail["row_id"]).to be_present
    expect(failed_detail["reason"]).to include("金額")
    expect(PaymentReceipt.find_by!(unique_key: "receipt-1").attributes).to include(
      "unique_key" => "receipt-1",
      "order_number" => "ORDER-MISSING",
      "payment_method" => "bank_transfer",
      "amount" => 1200,
      "match_status" => "unmatched",
      "match_reason" => "order_not_found"
    )
    expect(Order.exists?(order_number: "ORDER-MISSING")).to be(false)
  end

  it "rejects duplicate external keys and allows retrying only failed rows" do
    file = PaymentImportFile.create!(
      object_key: "convenience_store/receipts.csv",
      payment_method: "convenience_store"
    )
    duplicate_csv = <<~CSV
      unique_key,order_number,amount,received_at
      same-key,ORDER-1,1200,2026-12-01
      same-key,ORDER-2,2400,2026-12-02
      invalid-key,ORDER-3,invalid,2026-12-03
    CSV
    allow(client).to receive(:read).and_return(duplicate_csv)
    batch = BatchRun.create!(kind: "payment_csv_import", input: { file_id: file.id })

    expect { described_class.perform_now(batch.id) }.to change(PaymentReceipt, :count).by(1)
    batch.reload
    expect(batch.failure_count).to eq(2)

    failed_row = PaymentImportRow.find(
      batch.details.find { |detail| detail["reason"].to_s.include?("一意キー") }.fetch("row_id")
    )
    untouched_failed_row = PaymentImportRow.find(
      batch.details.find { |detail| detail["reason"].to_s.include?("金額") }.fetch("row_id")
    )
    failed_row.update!(raw_data: failed_row.raw_data.merge("unique_key" => "other-key"))
    retry_batch = BatchRun.create!(
      kind: "payment_csv_import",
      input: { row_ids: [ failed_row.id ], trigger: "manual" }
    )

    expect { described_class.perform_now(retry_batch.id) }.to change(PaymentReceipt, :count).by(1)
    expect(retry_batch.reload.total_count).to eq(1)
    expect(retry_batch.success_count).to eq(1)
    expect(failed_row.reload.status).to eq("imported")
    expect(untouched_failed_row.reload.status).to eq("failed")
    expect(PaymentReceipt.where(unique_key: "same-key").count).to eq(1)
  end

  it "enforces the unique-key constraint in the database" do
    receipt = PaymentReceipt.create!(
      unique_key: "database-unique",
      order_number: "ORDER-1",
      payment_method: "bank_transfer",
      amount: 100,
      received_at: Time.current
    )

    expect {
      PaymentReceipt.insert_all!([ receipt.attributes.except("id", "created_at", "updated_at") ])
    }.to raise_error(ActiveRecord::RecordNotUnique)
  end

  it "fails the batch when the storage client is not configured" do
    allow(client).to receive(:enabled?).and_return(false)
    expect {
      Payments::ScheduleImports.call(client: client)
    }.to raise_error(Payments::ImportStorageClient::NotConfigured)
  end
end
