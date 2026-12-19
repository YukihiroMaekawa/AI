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
    expect(batch.details.any? { |d| d["reason"].to_s.include?("販売用商品CDが存在しません") }).to be_truthy
  end

  it "rows sharing an order number become one order with merged lines" do
    expect {
      import_via_batch("spec/fixtures/files/orders_multi.csv")
    }.to change { Order.count }.by(1)
    order = Order.find_by!(order_number: "ORD-CSV-100")
    expect(order.order_lines.count).to eq(2)
    expect(order.total_quantity).to eq(6)
    expect(order.order_lines.find_by!(product_variant: product_variants(:one)).quantity).to eq(3)
  end

  it "imported orders have expected values and default status" do
    import_via_batch("spec/fixtures/files/orders.csv")
    order = Order.find_by(order_number: "ORD-CSV-002")
    expect(order.order_lines.first.product_variant).to eq(product_variants(:two))
    expect(order.status).to eq("pending")
    expect(order.delivery_date).to eq(Date.new(2026, 12, 16))
    expect(order.delivery_time_slot).to be_nil
    imported_order = Order.find_by!(order_number: "ORD-CSV-001")
    expect(imported_order.delivery_time_slot).to eq("morning")
    expect(imported_order.recipient_latitude).to eq(BigDecimal("35.681236"))
    expect(imported_order.recipient_longitude).to eq(BigDecimal("139.767125"))
  end

  it "imports legacy CSV files without optional delivery details" do
    content = <<~CSV
      order_number,customer_code,used_points,sales_code,quantity,recipient_name,recipient_address,recipient_phone,delivery_date,payment_method
      ORD-CSV-LEGACY,CUS-001,0,SKU-001,1,旧形式太郎,東京都千代田区1-1-1,,2026-12-20,credit_card
    CSV

    result = nil
    expect {
      result = Orders::OrderCsvImporter.call(content)
    }.to change { Order.count }.by(1)

    expect(result.imported).to eq(1)
    order = Order.find_by!(order_number: "ORD-CSV-LEGACY")
    expect(order.delivery_time_slot).to be_nil
    expect(order.recipient_latitude).to be_nil
    expect(order.recipient_longitude).to be_nil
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
    malformed = "order_number,customer_code,used_points,sales_code,quantity,recipient_name," \
                "recipient_address,recipient_phone,delivery_date,payment_method,delivery_time_slot," \
                "recipient_latitude,recipient_longitude\n" \
                "\"ORD-BAD,CUS-001,0,SKU-001,1,山田,東京,,2026-12-20,credit_card\n"

    result = nil
    expect {
      result = Orders::OrderCsvImporter.call(malformed)
    }.not_to change { Order.count }
    expect(result.imported).to eq(0)
    expect(result.errors.size).to eq(1)
    expect(result.errors.first[:line]).to eq(0)
    expect(result.errors.first[:reason]).to include("CSVを読み取れませんでした")
  end

  it "template download returns csv with headers" do
    get template_orders_path
    expect(response).to have_http_status(:success)
    expect(response.body).to include("order_number,customer_code,used_points,sales_code,quantity")
    expect(response.body.lines.first.strip).to eq(
        "order_number,customer_code,used_points,sales_code,quantity,recipient_name,recipient_address,recipient_phone,delivery_date,payment_method,delivery_time_slot,recipient_latitude,recipient_longitude"
      )
  end

  it "rejects a csv containing the abolished status column as a format error" do
    content = <<~CSV
      order_number,customer_code,used_points,sales_code,quantity,recipient_name,recipient_address,recipient_phone,delivery_date,payment_method,delivery_time_slot,recipient_latitude,recipient_longitude,status
      ORD-CSV-910,CUS-001,0,SKU-001,2,旧形式太郎,東京都千代田区1-1-1,,2026-12-20,credit_card,,shipped
    CSV

    result = nil
    expect {
      result = Orders::OrderCsvImporter.call(content)
    }.not_to change { Order.count }
    expect(result.imported).to eq(0)
    expect(result.errors.size).to eq(1)
    expect(result.errors.first[:line]).to eq(1)
    expect(result.errors.first[:reason]).to include("status")
  end

  it "rows that fail order validation are skipped with the validation reason" do
    content = <<~CSV
      order_number,customer_code,used_points,sales_code,quantity,recipient_name,recipient_address,recipient_phone,delivery_date,payment_method,delivery_time_slot,recipient_latitude,recipient_longitude
      ORD-CSV-900,CUS-001,0,SKU-001,2,,東京都千代田区1-1-1,,2026-12-20,credit_card,
    CSV

    result = nil
    expect {
      result = Orders::OrderCsvImporter.call(content)
    }.not_to change { Order.count }
    expect(result.imported).to eq(0)
    expect(result.skipped).to eq(1)
    expect(result.errors.size).to eq(1)
    expect(result.errors.first[:line]).to eq(2)
    expect(result.errors.first[:reason]).to be_present
  end

  it "rejects a csv without the customer_code column as a format error" do
    content = <<~CSV
      order_number,sales_code,quantity,recipient_name,recipient_address,recipient_phone,delivery_date,payment_method,delivery_time_slot,recipient_latitude,recipient_longitude
      ORD-CSV-920,SKU-001,2,旧形式太郎,東京都千代田区1-1-1,,2026-12-20,credit_card,
    CSV
    result = Orders::OrderCsvImporter.call(content)
    expect(result.imported).to eq(0)
    expect(result.errors.first[:reason]).to include("customer_code")
  end

  it "skips groups with an unknown customer code" do
    content = <<~CSV
      order_number,customer_code,used_points,sales_code,quantity,recipient_name,recipient_address,recipient_phone,delivery_date,payment_method,delivery_time_slot,recipient_latitude,recipient_longitude
      ORD-CSV-921,NO-SUCH,0,SKU-001,2,CSV太郎,東京都千代田区1-1-1,,2026-12-20,credit_card,
    CSV
    result = nil
    expect {
      result = Orders::OrderCsvImporter.call(content)
    }.not_to change { Order.count }
    expect(result.errors.first[:reason]).to include("顧客コードが存在しません: NO-SUCH")
  end

  it "redeems used points from the customer balance" do
    # ポイント利用は金額確定注文のみ（税抜1,000円×2個・税込2,200円）
    product_variants(:one).update!(price: 1000, tax_rate: 10)
    content = <<~CSV
      order_number,customer_code,used_points,sales_code,quantity,recipient_name,recipient_address,recipient_phone,delivery_date,payment_method,delivery_time_slot,recipient_latitude,recipient_longitude
      ORD-CSV-922,CUS-002,20,SKU-001,2,CSV太郎,東京都千代田区1-1-1,,2026-12-20,credit_card,
    CSV
    result = Orders::OrderCsvImporter.call(content)
    expect(result.imported).to eq(1)
    expect(customers(:cus_two).reload.point_balance).to eq(30)
    order = Order.find_by!(order_number: "ORD-CSV-922")
    expect(order.used_points).to eq(20)
    expect(order.total_amount).to eq(2180)
  end

  it "skips groups whose used points exceed the balance or are malformed" do
    over = <<~CSV
      order_number,customer_code,used_points,sales_code,quantity,recipient_name,recipient_address,recipient_phone,delivery_date,payment_method,delivery_time_slot,recipient_latitude,recipient_longitude
      ORD-CSV-923,CUS-002,51,SKU-001,2,CSV太郎,東京都千代田区1-1-1,,2026-12-20,credit_card,
    CSV
    result = Orders::OrderCsvImporter.call(over)
    expect(result.imported).to eq(0)
    expect(customers(:cus_two).reload.point_balance).to eq(50)

    malformed = <<~CSV
      order_number,customer_code,used_points,sales_code,quantity,recipient_name,recipient_address,recipient_phone,delivery_date,payment_method,delivery_time_slot,recipient_latitude,recipient_longitude
      ORD-CSV-924,CUS-002,abc,SKU-001,2,CSV太郎,東京都千代田区1-1-1,,2026-12-20,credit_card,
    CSV
    result = Orders::OrderCsvImporter.call(malformed)
    expect(result.imported).to eq(0)
    expect(result.errors.first[:reason]).to include("使用ポイントが不正です: abc")
  end

  it "importer handles BOM and duplicate rows inside the file" do
    content = "\uFEFF" + File.read(Rails.root.join("spec/fixtures/files/orders.csv"))
    result = Orders::OrderCsvImporter.call(content)
    expect(result.imported).to eq(2)
    expect(result.skipped).to eq(3)
  end

  it "rejects an oversized file at upload without creating a batch" do
    file = Tempfile.new([ "orders", ".csv" ])
    file.write("x" * (BaseCsvImporter::MAX_FILE_BYTES + 1))
    file.rewind

    expect {
      post import_orders_path,
           params: { file: Rack::Test::UploadedFile.new(file.path, "text/csv") }
    }.not_to change { BatchRun.count }
    expect(response).to redirect_to(import_orders_path)
  ensure
    file&.close!
  end

  it "rejects a file with too many data rows at upload without creating a batch" do
    header = Orders::OrderCsvImporter::HEADERS.join(",")
    rows = Array.new(BaseCsvImporter::MAX_DATA_ROWS + 1) do |i|
      format("ORD-MANY-%05d,CUS-001,0,SKU-001,1,CSV太郎,東京都,,2026-12-20,credit_card", i)
    end
    file = Tempfile.new([ "orders", ".csv" ])
    file.write(([ header ] + rows).join("\n"))
    file.rewind

    expect {
      post import_orders_path,
           params: { file: Rack::Test::UploadedFile.new(file.path, "text/csv") }
    }.not_to change { BatchRun.count }
    expect(response).to redirect_to(import_orders_path)
  ensure
    file&.close!
  end

  # 商品コード・販売用商品CD・SKU が異なる商品で、注文CSVは販売用商品CDでだけ解決できる。
  it "resolves sales_code only, not sku or product code" do
    variant = create_product_with_distinct_codes(code: "0001", sales_code: "0001-1", sku: "1111")
    header = "order_number,customer_code,used_points,sales_code,quantity,recipient_name," \
             "recipient_address,recipient_phone,delivery_date,payment_method"
    date = (Date.current + 7).iso8601
    row = ->(number, code) { "#{number},CUS-001,0,#{code},2,山田,東京,,#{date},credit_card" }
    content = ([ header, row.call("ORD-DIST-1", "0001-1"), row.call("ORD-DIST-2", "1111"),
                 row.call("ORD-DIST-3", "0001") ]).join("\n")

    result = nil
    expect { result = Orders::OrderCsvImporter.call(content) }
      .to change { Order.count }.by(1)
    expect(result.imported).to eq(1)
    expect(result.skipped).to eq(2)
    order = Order.find_by!(order_number: "ORD-DIST-1")
    expect(order.order_lines.sole.product_variant).to eq(variant)
    expect(result.errors.map { |e| e[:reason] }.join).to include("販売用商品CDが存在しません")
  end
  it "imports payment_method, and skips blank and invalid values" do
    content = <<~CSV
      order_number,customer_code,used_points,sales_code,quantity,recipient_name,recipient_address,recipient_phone,delivery_date,payment_method
      ORD-CSV-930,CUS-001,0,SKU-001,1,CSV太郎,東京都,,2026-12-20,convenience_store
      ORD-CSV-931,CUS-001,0,SKU-001,1,CSV太郎,東京都,,2026-12-20,
      ORD-CSV-932,CUS-001,0,SKU-001,1,CSV太郎,東京都,,2026-12-20,bitcoin
    CSV
    result = Orders::OrderCsvImporter.call(content)
    expect(result.imported).to eq(1)
    expect(result.skipped).to eq(2)
    expect(Order.find_by!(order_number: "ORD-CSV-930").payment_method).to eq("convenience_store")
    expect(Order.find_by(order_number: "ORD-CSV-931")).to be_nil
    reasons = result.errors.map { |e| e[:reason] }
    expect(reasons).to include("支払い方法が未入力です")
    expect(reasons.join).to include("支払い方法が不正です: bitcoin")
  end
end
