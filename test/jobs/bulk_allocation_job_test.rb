# frozen_string_literal: true

require "test_helper"

class BulkAllocationJobTest < ActiveJob::TestCase
  test "allocates pending orders and records per-order results on the batch" do
    big = create_order_with_line(
      order_number: "ORD-JOB-902", product: products(:one), quantity: 999,
      recipient_name: "大量太郎", recipient_address: "東京都",
      delivery_date: Date.new(2026, 12, 24), status: "pending"
    )
    batch = BatchRun.create!(
      kind: "bulk_allocation", total_count: 2,
      input: { order_ids: [ orders(:ord_001).id, big.id ] }
    )

    BulkAllocationJob.perform_now(batch.id)

    batch.reload
    assert_equal "completed", batch.status
    assert_equal 1, batch.success_count
    assert_equal 1, batch.failure_count
    assert batch.started_at.present?
    assert batch.finished_at.present?
    assert_equal "allocated", orders(:ord_001).reload.status
    assert_equal "pending", big.reload.status
    failure = batch.details.find { |d| !d["ok"] }
    assert_equal "ORD-JOB-902", failure["label"]
    assert_match "在庫が不足", failure["reason"]
  end

  test "nonexistent orders are out of scope and the batch still completes" do
    batch = BatchRun.create!(kind: "bulk_allocation", total_count: 1, input: { order_ids: [ 999_999 ] })
    # 対象が存在しない場合は全件対象外として完了する（例外にはならない）。
    # バッチ自体が失敗する経路は BatchJobTest で担保する
    BulkAllocationJob.perform_now(batch.id)
    assert_equal "completed", batch.reload.status
    assert_equal 0, batch.success_count
  end
end
