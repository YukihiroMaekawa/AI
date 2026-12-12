# frozen_string_literal: true

require "rails_helper"

RSpec.describe "Orders CSV import" do
  def upload(path)
    Rack::Test::UploadedFile.new(Rails.root.join(path), "text/csv")
  end

  # アップロード→バッチ作成→ワーカー実行までを通す
  def import_via_batch(path)
    post import_orders_path, params: { file: upload(path) }
    batch = BatchRun.last
    CsvImportJob.perform_now(batch.id)
    batch.reload
  end

  it "import page renders the orders/import component" do
    get import_orders_path
    expect(response).to have_http_status(:success)
    expect(response.body).to include('"component":"orders/import"')
  end

  it "import creates valid rows and reports skipped rows with reasons on the batch" do
    batch = nil
    expect {
      batch = import_via_batch("spec/fixtures/files/orders.csv")
    }.to change { Order.count }.by(2)
    expect(batch.status).to eq("completed")
    expect(batch.success_count).to eq(2)
    expect(batch.failure_count).to eq(3)
    expect(batch.details.any? { |d| d["reason"].to_s.include?("商品コードが存在しません") }).to be_truthy
  end

  it "rows sharing an order number become one order with merged lines" do
    expect {
      import_via_batch("spec/fixtures/files/orders_multi.csv")
    }.to change { Order.count }.by(1)
    order = Order.find_by!(order_number: "ORD-CSV-100")
    expect(order.order_lines.count).to eq(2)
    expect(order.total_quantity).to eq(6)
    expect(order.order_lines.find_by!(product: products(:one)).quantity).to eq(3)
  end

  it "imported orders have expected values and default status" do
    import_via_batch("spec/fixtures/files/orders.csv")
    order = Order.find_by(order_number: "ORD-CSV-002")
    expect(order.order_lines.first.product).to eq(products(:two))
    expect(order.status).to eq("pending")
    expect(order.delivery_date).to eq(Date.new(2026, 12, 16))
  end

  it "missing headers are reported on the batch and nothing is imported" do
    batch = nil
    expect {
      batch = import_via_batch("spec/fixtures/files/orders_bad_header.csv")
    }.not_to change { Order.count }
    expect(batch.details.any? { |d| d["reason"].to_s.include?("ヘッダーが不足しています") }).to be_truthy
  end

  it "no file selected does not create a batch" do
    expect {
      expect {
        post import_orders_path, params: {}
      }.not_to change { BatchRun.count }
    }.not_to change { Order.count }
  end

  it "malformed csv is reported as an error and imports nothing" do
    # 閉じていない引用符は CSV::MalformedCSVError になる
    malformed = "order_number,product_code,quantity,recipient_name,recipient_address," \
                "recipient_phone,delivery_date\n\"ORD-BAD,SKU-001,1,山田,東京,,2026-12-20\n"

    result = nil
    expect {
      result = OrderCsvImporter.new.import(malformed)
    }.not_to change { Order.count }
    expect(result.imported).to eq(0)
    expect(result.errors.size).to eq(1)
    expect(result.errors.first[:line]).to eq(0)
    expect(result.errors.first[:reason]).to include("CSVを読み取れませんでした")
  end

  it "template download returns csv with headers" do
    get template_orders_path
    expect(response).to have_http_status(:success)
    expect(response.body).to include("order_number,product_code,quantity")
    expect(response.body.lines.first.strip).to eq(
        "order_number,product_code,quantity,recipient_name,recipient_address,recipient_phone,delivery_date"
      )
  end

  it "rejects a csv containing the abolished status column as a format error" do
    content = <<~CSV
      order_number,product_code,quantity,recipient_name,recipient_address,recipient_phone,delivery_date,status
      ORD-CSV-910,SKU-001,2,旧形式太郎,東京都千代田区1-1-1,,2026-12-20,shipped
    CSV

    result = nil
    expect {
      result = OrderCsvImporter.new.import(content)
    }.not_to change { Order.count }
    expect(result.imported).to eq(0)
    expect(result.errors.size).to eq(1)
    expect(result.errors.first[:line]).to eq(1)
    expect(result.errors.first[:reason]).to include("status")
  end

  it "rows that fail order validation are skipped with the validation reason" do
    content = <<~CSV
      order_number,product_code,quantity,recipient_name,recipient_address,recipient_phone,delivery_date
      ORD-CSV-900,SKU-001,2,,東京都千代田区1-1-1,,2026-12-20
    CSV

    result = nil
    expect {
      result = OrderCsvImporter.new.import(content)
    }.not_to change { Order.count }
    expect(result.imported).to eq(0)
    expect(result.skipped).to eq(1)
    expect(result.errors.size).to eq(1)
    expect(result.errors.first[:line]).to eq(2)
    expect(result.errors.first[:reason]).to be_present
  end

  it "importer handles BOM and duplicate rows inside the file" do
    content = "\uFEFF" + File.read(Rails.root.join("spec/fixtures/files/orders.csv"))
    result = OrderCsvImporter.new.import(content)
    expect(result.imported).to eq(2)
    expect(result.skipped).to eq(3)
  end
end
