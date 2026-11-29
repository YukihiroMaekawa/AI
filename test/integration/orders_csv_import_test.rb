# frozen_string_literal: true

require "test_helper"

class OrdersCsvImportIntegrationTest < ActionDispatch::IntegrationTest
  def upload(path)
    Rack::Test::UploadedFile.new(Rails.root.join(path), "text/csv")
  end

  test "import page renders the orders/import component" do
    get import_orders_path
    assert_response :success
    assert_match '"component":"orders/import"', response.body
  end

  test "import creates valid rows and reports skipped rows with reasons" do
    assert_difference "Order.count", 2 do
      post import_orders_path, params: { file: upload("test/fixtures/files/orders.csv") }
    end
    assert_redirected_to import_orders_path

    follow_redirect!
    assert_match '"imported":2', response.body
    assert_match '"skipped":3', response.body
    assert_match "商品コードが存在しません", response.body
  end

  test "rows sharing an order number become one order with merged lines" do
    assert_difference "Order.count", 1 do
      post import_orders_path, params: { file: upload("test/fixtures/files/orders_multi.csv") }
    end
    order = Order.find_by!(order_number: "ORD-CSV-100")
    assert_equal 2, order.order_lines.count
    assert_equal 6, order.total_quantity
    assert_equal 3, order.order_lines.find_by!(product: products(:one)).quantity
  end

  test "imported orders have expected values and default status" do
    post import_orders_path, params: { file: upload("test/fixtures/files/orders.csv") }
    order = Order.find_by(order_number: "ORD-CSV-002")
    assert_equal products(:two), order.order_lines.first.product
    assert_equal "pending", order.status
    assert_equal Date.new(2026, 12, 16), order.delivery_date
  end

  test "missing headers are reported and nothing is imported" do
    assert_no_difference "Order.count" do
      post import_orders_path, params: { file: upload("test/fixtures/files/orders_bad_header.csv") }
    end
    follow_redirect!
    assert_match "ヘッダーが不足しています", response.body
  end

  test "no file selected does not import" do
    assert_no_difference "Order.count" do
      post import_orders_path, params: {}
    end
  end

  test "template download returns csv with headers" do
    get template_orders_path
    assert_response :success
    assert_match "order_number,product_code,quantity", response.body
  end

  test "importer handles BOM and duplicate rows inside the file" do
    content = "\uFEFF" + File.read(Rails.root.join("test/fixtures/files/orders.csv"))
    result = OrderCsvImporter.new.import(content)
    assert_equal 2, result.imported
    assert_equal 3, result.skipped
  end
end
