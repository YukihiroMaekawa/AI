# frozen_string_literal: true

require "rails_helper"

RSpec.describe "Inbound schedules CSV import" do
  def upload(path)
    Rack::Test::UploadedFile.new(Rails.root.join(path), "text/csv")
  end

  # アップロード→バッチ作成→ワーカー実行までを通す
  def import_via_batch(path)
    post import_inbound_schedules_path, params: { file: upload(path) }
    batch = BatchRun.last
    InboundCsvImportJob.perform_now(batch.id)
    batch.reload
  end

  it "import page renders the inbound_schedules/import component" do
    get import_inbound_schedules_path
    expect(response).to have_http_status(:success)
    expect(response.body).to include('"component":"inbound_schedules/import"')
  end

  it "import creates valid rows and reports skipped rows with reasons on the batch" do
    batch = nil
    expect {
      batch = import_via_batch("spec/fixtures/files/inbound_schedules.csv")
    }.to change { InboundSchedule.count }.by(2)
    expect(batch.kind).to eq("inbound_csv_import")
    expect(batch.status).to eq("completed")
    expect(batch.success_count).to eq(2)
    expect(batch.failure_count).to eq(5)
    expect(batch.details.any? { |d| d["reason"].to_s.include?("SKUが存在しません") }).to be_truthy
    expect(batch.details.any? { |d| d["reason"].to_s.include?("仕入先コードが存在しません") }).to be_truthy
    expect(batch.details.any? { |d| d["reason"].to_s.include?("倉庫コードが存在しません") }).to be_truthy
    expect(batch.details.any? { |d| d["reason"].to_s.include?("入庫予定番号が重複しています") }).to be_truthy
  end

  it "rows sharing a schedule number become one schedule with merged lines" do
    expect {
      import_via_batch("spec/fixtures/files/inbound_schedules_multi.csv")
    }.to change { InboundSchedule.count }.by(1)
    schedule = InboundSchedule.find_by!(schedule_number: "INB-CSV-100")
    expect(schedule.inbound_schedule_lines.count).to eq(2)
    expect(schedule.total_quantity).to eq(6)
    expect(schedule.inbound_schedule_lines.find_by!(product_variant: product_variants(:one)).quantity).to eq(3)
  end

  it "imported schedules have expected values and pending status" do
    import_via_batch("spec/fixtures/files/inbound_schedules.csv")
    schedule = InboundSchedule.find_by(schedule_number: "INB-CSV-002")
    expect(schedule.supplier).to eq(suppliers(:sup_two))
    expect(schedule.warehouse).to eq(warehouses(:sub))
    expect(schedule.scheduled_date).to eq(Date.new(2026, 12, 21))
    expect(schedule.status).to eq("pending")
    expect(schedule.inbound_schedule_lines.first.product_variant).to eq(product_variants(:two))
  end

  it "missing headers are reported on the batch and nothing is imported" do
    batch = nil
    expect {
      batch = import_via_batch("spec/fixtures/files/inbound_schedules_bad_header.csv")
    }.not_to change { InboundSchedule.count }
    expect(batch.details.any? { |d| d["reason"].to_s.include?("ヘッダーが不足しています") }).to be_truthy
  end

  it "no file selected does not create a batch" do
    expect {
      expect {
        post import_inbound_schedules_path, params: {}
      }.not_to change { BatchRun.count }
    }.not_to change { InboundSchedule.count }
  end

  it "template download returns csv with headers" do
    get template_inbound_schedules_path
    expect(response).to have_http_status(:success)
    expect(response.body).to include("schedule_number,supplier_code,warehouse_code")
  end

  it "rows that fail schedule validation are skipped with the validation reason" do
    content = <<~CSV
      schedule_number,supplier_code,warehouse_code,scheduled_date,sku,quantity
      INB-CSV-900,SUP-001,MAIN,,SKU-001,2
    CSV

    result = nil
    expect {
      result = Inbound::InboundCsvImporter.new.call(content)
    }.not_to change { InboundSchedule.count }
    expect(result.imported).to eq(0)
    expect(result.skipped).to eq(1)
    expect(result.errors.size).to eq(1)
    expect(result.errors.first[:line]).to eq(2)
    expect(result.errors.first[:reason]).to be_present
  end

  it "importer handles BOM and duplicate rows inside the file" do
    content = "\uFEFF" + File.read(Rails.root.join("spec/fixtures/files/inbound_schedules.csv"))
    result = Inbound::InboundCsvImporter.new.call(content)
    expect(result.imported).to eq(2)
    expect(result.skipped).to eq(5)
  end

  # 商品コード・販売用商品CD・SKU が異なる商品で、入庫CSVはSKUでだけ解決できる。
  it "resolves sku only, not sales_code or product code" do
    variant = create_product_with_distinct_codes(code: "0001", sales_code: "0001-1", sku: "1111")
    header = "schedule_number,supplier_code,warehouse_code,scheduled_date,sku,quantity"
    date = (Date.current + 7).iso8601
    row = ->(number, code) { "#{number},SUP-001,MAIN,#{date},#{code},5" }
    content = ([ header, row.call("INB-DIST-1", "1111"), row.call("INB-DIST-2", "0001-1"),
                 row.call("INB-DIST-3", "0001") ]).join("\n")

    result = nil
    expect { result = Inbound::InboundCsvImporter.new.call(content) }
      .to change { InboundSchedule.count }.by(1)
    expect(result.imported).to eq(1)
    expect(result.skipped).to eq(2)
    schedule = InboundSchedule.find_by!(schedule_number: "INB-DIST-1")
    expect(schedule.inbound_schedule_lines.sole.product_variant).to eq(variant)
    expect(result.errors.map { |e| e[:reason] }.join).to include("SKUが存在しません")
  end
end
