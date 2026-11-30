# frozen_string_literal: true

require "test_helper"

class BatchRunsIntegrationTest < ActionDispatch::IntegrationTest
  test "index lists batch runs with status and counts" do
    batch = BatchRun.create!(kind: "bulk_allocation", total_count: 3)
    batch.finish!(success_count: 2, failure_count: 1,
                  details: [ { "label" => "ORD-1", "ok" => true, "reason" => nil } ])
    get batch_runs_path
    assert_response :success
    assert_match '"component":"batches/index"', response.body
    assert_match "一括引当", response.body
    assert_match "完了", response.body
  end

  test "show displays batch details" do
    batch = BatchRun.create!(kind: "csv_import", total_count: 2)
    batch.finish!(success_count: 1, failure_count: 1,
                  details: [ { "label" => "3行目", "ok" => false, "reason" => "商品コードが存在しません" } ])
    get batch_run_path(batch)
    assert_response :success
    assert_match '"component":"batches/show"', response.body
    assert_match "商品コードが存在しません", response.body
  end

  test "show displays a running batch with started_at and no finished_at" do
    batch = BatchRun.create!(kind: "bulk_allocation", total_count: 3)
    batch.start!

    get batch_run_path(batch)
    assert_response :success
    assert_match '"component":"batches/show"', response.body
    assert_match(/"started_at":"\d{4}-\d{2}-\d{2}T/, response.body)
    assert_match '"finished_at":null', response.body
    assert_match '"running":true', response.body
  end

  test "csv import endpoint creates a batch and redirects to it" do
    file = Rack::Test::UploadedFile.new(Rails.root.join("test/fixtures/files/orders.csv"), "text/csv")
    batch = nil
    assert_difference "BatchRun.count", 1 do
      post import_orders_path, params: { file: file }
      batch = BatchRun.last
    end
    assert_redirected_to batch_run_path(batch)
    assert_equal "csv_import", batch.kind
    assert_includes batch.payload, "ORD-CSV-001"
    # ワーカー未実行の間はまだ取り込まれない
    assert_nil Order.find_by(order_number: "ORD-CSV-001")
  end
end
