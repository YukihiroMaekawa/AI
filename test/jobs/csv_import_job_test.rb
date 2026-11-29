# frozen_string_literal: true

require "test_helper"

class CsvImportJobTest < ActiveJob::TestCase
  test "imports orders from the payload and records counts on the batch" do
    csv = File.read(Rails.root.join("test/fixtures/files/orders.csv"))
    batch = BatchRun.create!(kind: "csv_import", total_count: 5, payload: csv)

    assert_difference "Order.count", 2 do
      CsvImportJob.perform_now(batch.id)
    end

    batch.reload
    assert_equal "completed", batch.status
    assert_equal 2, batch.success_count
    assert_equal 3, batch.failure_count
    assert batch.details.any? { |d| d["reason"].to_s.include?("商品コードが存在しません") }
  end
end
