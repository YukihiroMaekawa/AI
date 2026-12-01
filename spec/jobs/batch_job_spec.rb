# frozen_string_literal: true

require "rails_helper"

# BatchJob concern の外枠（開始・完了・失敗の記録）のテスト。
# 実際のジョブは run_batch の中身だけが違うため、最小の実装を持つ
# テスト用ジョブで concern の契約を直接担保する。
RSpec.describe BatchJob do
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

  it "perform starts the batch and leaves it completed when run_batch finishes it" do
    batch = BatchRun.create!(kind: "bulk_allocation", total_count: 1)

    FinishingJob.perform_now(batch.id)

    batch.reload
    expect(batch.status).to eq("completed")
    expect(batch.started_at).to be_present
    expect(batch.finished_at).to be_present
    expect(batch.success_count).to eq(1)
  end

  it "an unexpected error marks the batch as failed and is re-raised" do
    batch = BatchRun.create!(kind: "bulk_allocation", total_count: 1)

    expect {
      ExplodingJob.perform_now(batch.id)
    }.to raise_error(RuntimeError) { |error|
      expect(error.message).to eq("kaboom")
    }

    batch.reload
    expect(batch.status).to eq("failed")
    expect(batch.error_message).to eq("RuntimeError: kaboom")
    expect(batch.started_at).to be_present
    expect(batch.finished_at).to be_present
  end

  it "a missing batch run raises and records nothing" do
    expect {
      FinishingJob.perform_now(999_999)
    }.to raise_error(ActiveRecord::RecordNotFound)
    expect(BatchRun.where(status: "failed").count).to eq(0)
  end
end
