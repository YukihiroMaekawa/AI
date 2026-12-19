# frozen_string_literal: true

require "rails_helper"

RSpec.describe CsvImportJob do
  it "imports orders from the payload and records counts on the batch" do
    csv = File.read(Rails.root.join("spec/fixtures/files/orders.csv"))
    batch = BatchRun.create!(kind: "csv_import", payload: csv)

    expect {
      CsvImportJob.perform_now(batch.id)
    }.to change { Order.count }.by(2)

    batch.reload
    expect(batch.status).to eq("completed")
    expect(batch.total_count).to eq(5)
    expect(batch.success_count).to eq(2)
    expect(batch.failure_count).to eq(3)
    expect(batch.details.any? { |d| d["reason"].to_s.include?("販売用商品CDが存在しません") }).to be_truthy
  end

  # 委譲検証: 取り込み自体はインポーターのspecで担保し、ジョブは payload の
  # 受け渡しと結果集計だけを検証する
  it "delegates import to the importer class with the payload" do
    batch = BatchRun.create!(kind: "csv_import", total_count: 2, payload: "csv-body")
    result = BaseCsvImporter::Result.new(
      imported: 1, skipped: 1, errors: [ { line: 3, reason: "販売用商品CDが存在しません" } ]
    )
    importer_class = class_double(Orders::OrderCsvImporter)
    allow(importer_class).to receive(:data_row_count).with("csv-body").and_return(2)
    allow(importer_class).to receive(:call).and_return(result)
    allow(CsvImportJob).to receive(:importer_class).and_return(importer_class)

    CsvImportJob.perform_now(batch.id)

    expect(importer_class).to have_received(:call).with("csv-body")
    batch.reload
    expect(batch.total_count).to eq(2)
    expect(batch.success_count).to eq(1)
    expect(batch.failure_count).to eq(1)
    expect(batch.details).to eq(
      [ { "label" => "3行目", "ok" => false, "reason" => "販売用商品CDが存在しません" } ]
    )
  end
end
