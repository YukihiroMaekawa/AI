# frozen_string_literal: true

require "test_helper"

# BatchJob concern の外枠（開始・完了・失敗の記録）のテスト。
# 実際のジョブは run_batch の中身だけが違うため、最小の実装を持つ
# テスト用ジョブで concern の契約を直接担保する。
class BatchJobTest < ActiveJob::TestCase
  # run_batch が完了処理まで行う正常系ジョブ
  class FinishingJob < ApplicationJob
    def run_batch(batch)
      batch.finish!(success_count: 1, failure_count: 0, details: [])
    end
  end

  # run_batch の途中で想定外の例外を上げるジョブ
  class ExplodingJob < ApplicationJob
    def run_batch(_batch)
      raise "kaboom"
    end
  end

  test "perform starts the batch and leaves it completed when run_batch finishes it" do
    batch = BatchRun.create!(kind: "bulk_allocation", total_count: 1)

    FinishingJob.perform_now(batch.id)

    batch.reload
    assert_equal "completed", batch.status
    assert batch.started_at.present?
    assert batch.finished_at.present?
    assert_equal 1, batch.success_count
  end

  test "an unexpected error marks the batch as failed and is re-raised" do
    batch = BatchRun.create!(kind: "bulk_allocation", total_count: 1)

    error = assert_raises(RuntimeError) { ExplodingJob.perform_now(batch.id) }
    assert_equal "kaboom", error.message

    batch.reload
    assert_equal "failed", batch.status
    assert_equal "RuntimeError: kaboom", batch.error_message
    assert batch.started_at.present?
    assert batch.finished_at.present?
  end

  test "a missing batch run raises and records nothing" do
    assert_raises(ActiveRecord::RecordNotFound) { FinishingJob.perform_now(999_999) }
    assert_equal 0, BatchRun.where(status: "failed").count
  end
end
