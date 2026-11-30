# frozen_string_literal: true

require "test_helper"

class OrdersCsvImportIntegrationTest < ActionDispatch::IntegrationTest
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

  test "import page renders the orders/import component" do
    get import_orders_path
    assert_response :success
    assert_match '"component":"orders/import"', response.body
  end

  test "import creates valid rows and reports skipped rows with reasons on the batch" do
    batch = nil
    assert_difference "Order.count", 2 do
      batch = import_via_batch("test/fixtures/files/orders.csv")
    end
    assert_equal "completed", batch.status
    assert_equal 2, batch.success_count
    assert_equal 3, batch.failure_count
    assert batch.details.any? { |d| d["reason"].to_s.include?("商品コードが存在しません") }
  end

  test "rows sharing an order number become one order with merged lines" do
    assert_difference "Order.count", 1 do
      import_via_batch("test/fixtures/files/orders_multi.csv")
    end
    order = Order.find_by!(order_number: "ORD-CSV-100")
    assert_equal 2, order.order_lines.count
    assert_equal 6, order.total_quantity
    assert_equal 3, order.order_lines.find_by!(product: products(:one)).quantity
  end

  test "imported orders have expected values and default status" do
    import_via_batch("test/fixtures/files/orders.csv")
    order = Order.find_by(order_number: "ORD-CSV-002")
    assert_equal products(:two), order.order_lines.first.product
    assert_equal "pending", order.status
    assert_equal Date.new(2026, 12, 16), order.delivery_date
  end

  test "missing headers are reported on the batch and nothing is imported" do
    batch = nil
    assert_no_difference "Order.count" do
      batch = import_via_batch("test/fixtures/files/orders_bad_header.csv")
    end
    assert batch.details.any? { |d| d["reason"].to_s.include?("ヘッダーが不足しています") }
  end

  test "no file selected does not create a batch" do
    assert_no_difference [ "Order.count", "BatchRun.count" ] do
      post import_orders_path, params: {}
    end
  end

  test "template download returns csv with headers" do
    get template_orders_path
    assert_response :success
    assert_match "order_number,product_code,quantity", response.body
  end

  test "rows that fail order validation are skipped with the validation reason" do
    content = <<~CSV
      order_number,product_code,quantity,recipient_name,recipient_address,recipient_phone,delivery_date,status
      ORD-CSV-900,SKU-001,2,,東京都千代田区1-1-1,,2026-12-20,pending
    CSV

    result = nil
    assert_no_difference "Order.count" do
      result = OrderCsvImporter.new.import(content)
    end
    assert_equal 0, result.imported
    assert_equal 1, result.skipped
    assert_equal 1, result.errors.size
    assert_equal 2, result.errors.first[:line]
    assert result.errors.first[:reason].present?
  end

  test "importer handles BOM and duplicate rows inside the file" do
    content = "\uFEFF" + File.read(Rails.root.join("test/fixtures/files/orders.csv"))
    result = OrderCsvImporter.new.import(content)
    assert_equal 2, result.imported
    assert_equal 3, result.skipped
  end
end
