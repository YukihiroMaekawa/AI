# frozen_string_literal: true

require "test_helper"

class BatchRunTest < ActiveSupport::TestCase
  test "start! moves the run to processing and records started_at" do
    run = BatchRun.create!(kind: "bulk_allocation")
    assert_equal "queued", run.status
    assert run.running?
    assert_nil run.started_at

    run.start!

    assert_equal "processing", run.reload.status
    assert run.started_at.present?
    assert run.running?
  end

  test "finish! completes the run with counts, details and finished_at" do
    run = BatchRun.create!(kind: "csv_import", total_count: 5)
    run.start!
    details = [
      { "label" => "ORD-1", "ok" => true },
      { "label" => "ORD-2", "ok" => false, "reason" => "在庫不足" }
    ]

    run.finish!(success_count: 4, failure_count: 1, details: details)

    run.reload
    assert_equal "completed", run.status
    assert_equal 5, run.total_count
    assert_equal 4, run.success_count
    assert_equal 1, run.failure_count
    assert_equal details, run.details
    assert run.finished_at.present?
    assert_not run.running?
    assert_operator run.duration_seconds, :>=, 0
  end

  test "fail! marks the run as failed with the error message and finished_at" do
    run = BatchRun.create!(kind: "box_packing")
    run.start!

    run.fail!(RuntimeError.new("boom"))

    run.reload
    assert_equal "failed", run.status
    assert_equal "RuntimeError: boom", run.error_message
    assert run.finished_at.present?
    assert_not run.running?
  end

  test "kind and status must be known values" do
    assert_not BatchRun.new(kind: "unknown_kind").valid?
    assert_not BatchRun.new(kind: "bulk_allocation", status: "unknown").valid?
    assert BatchRun.new(kind: "slip_export").valid?
  end

  test "labels return the Japanese names for kind and status" do
    run = BatchRun.new(kind: "csv_import", status: "processing")
    assert_equal "注文CSV取り込み", run.kind_label
    assert_equal "処理中", run.status_label
  end

  test "duration_seconds is nil until the run has both timestamps" do
    run = BatchRun.create!(kind: "slip_export")
    assert_nil run.duration_seconds
    run.start!
    assert_nil run.reload.duration_seconds
  end
end
