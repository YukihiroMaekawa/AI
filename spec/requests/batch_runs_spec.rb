# frozen_string_literal: true

require "rails_helper"

RSpec.describe "Batch runs" do
  it "index lists batch runs with status and counts" do
    batch = BatchRun.create!(kind: "bulk_allocation", total_count: 3)
    batch.finish!(success_count: 2, failure_count: 1,
                  details: [ { "label" => "ORD-1", "ok" => true, "reason" => nil } ])
    get batch_runs_path
    expect(response).to have_http_status(:success)
    expect(response.body).to include('"component":"batches/index"')
    expect(response.body).to include("一括引当")
    expect(response.body).to include("完了")
  end

  it "show displays batch details" do
    batch = BatchRun.create!(kind: "csv_import", total_count: 2)
    batch.finish!(success_count: 1, failure_count: 1,
                  details: [ { "label" => "3行目", "ok" => false, "reason" => "商品コードが存在しません" } ])
    get batch_run_path(batch)
    expect(response).to have_http_status(:success)
    expect(response.body).to include('"component":"batches/show"')
    expect(response.body).to include("商品コードが存在しません")
  end

  it "show displays a running batch with started_at and no finished_at" do
    batch = BatchRun.create!(kind: "bulk_allocation", total_count: 3)
    batch.start!

    get batch_run_path(batch)
    expect(response).to have_http_status(:success)
    expect(response.body).to include('"component":"batches/show"')
    expect(response.body).to match(/"started_at":"\d{4}-\d{2}-\d{2}T/)
    expect(response.body).to include('"finished_at":null')
    expect(response.body).to include('"running":true')
  end

  it "starts a batch for one failed payment-import row" do
    file = PaymentImportFile.create!(
      object_key: "bank_transfer/retry.csv",
      payment_method: "bank_transfer"
    )
    batch = BatchRun.create!(kind: "payment_csv_import")
    row = PaymentImportRow.create!(
      payment_import_file: file,
      batch_run: batch,
      line_number: 2,
      payment_method: "bank_transfer",
      raw_data: {},
      status: "failed",
      error_message: "invalid amount"
    )
    batch.finish!(
      success_count: 0,
      failure_count: 1,
      details: [ { "label" => row.label, "ok" => false, "reason" => row.error_message,
                   "row_id" => row.id } ]
    )

    get batch_run_path(batch)
    expect(response.body).to include('"retryable":true')

    expect {
      post retry_payment_import_row_batch_run_path(batch), params: { row_id: row.id }
    }.to change(BatchRun, :count).by(1)

    retry_batch = BatchRun.last
    expect(response).to redirect_to(batch_run_path(retry_batch))
    expect(retry_batch.input).to include("row_ids" => [ row.id ], "trigger" => "manual")
  end

  it "requires update permission to retry a payment-import row" do
    file = PaymentImportFile.create!(
      object_key: "bank_transfer/permission.csv",
      payment_method: "bank_transfer"
    )
    batch = BatchRun.create!(kind: "payment_csv_import")
    row = PaymentImportRow.create!(
      payment_import_file: file,
      batch_run: batch,
      line_number: 2,
      payment_method: "bank_transfer",
      raw_data: {},
      status: "failed"
    )
    user = create_user_with_screens(
      [ "batch_runs" ],
      email: "batch-reader@example.com",
      role_name: "バッチ参照",
      operations: [ "read" ]
    )
    sign_in_as(user)

    expect {
      post retry_payment_import_row_batch_run_path(batch), params: { row_id: row.id }
    }.not_to change(BatchRun, :count)
    expect(response).to have_http_status(:forbidden)
  end

  it "csv import endpoint creates a batch and redirects to it" do
    file = Rack::Test::UploadedFile.new(Rails.root.join("spec/fixtures/files/orders.csv"), "text/csv")
    batch = nil
    expect {
      post import_orders_path, params: { file: file }
      batch = BatchRun.last
    }.to change { BatchRun.count }.by(1)
    expect(response).to redirect_to(batch_run_path(batch))
    expect(batch.kind).to eq("csv_import")
    expect(batch.payload).to include("ORD-CSV-001")
    # ワーカー未実行の間はまだ取り込まれない
    expect(Order.find_by(order_number: "ORD-CSV-001")).to be_nil
  end
end
