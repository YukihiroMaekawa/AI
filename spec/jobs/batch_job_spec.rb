# frozen_string_literal: true

require "rails_helper"

# BatchJob concern の外枠（開始・完了・失敗の記録）のテスト。
# 実際のジョブは run_batch の中身だけが違うため、最小の実装を持つ
# テスト用ジョブで concern の契約を直接担保する。
RSpec.describe BatchJob do
  it "perform starts the batch and leaves it completed when run_batch finishes it" do
    batch = BatchRun.create!(kind: "bulk_allocation", total_count: 1)

    TestJobs::FinishingJob.perform_now(batch.id)

    batch.reload
    expect(batch.status).to eq("completed")
    expect(batch.started_at).to be_present
    expect(batch.finished_at).to be_present
    expect(batch.success_count).to eq(1)
  end

  it "an unexpected error marks the batch as failed and is re-raised" do
    batch = BatchRun.create!(kind: "bulk_allocation", total_count: 1)

    expect {
      TestJobs::ExplodingJob.perform_now(batch.id)
    }.to raise_error(RuntimeError) { |error|
      expect(error.message).to eq("kaboom")
    }

    batch.reload
    expect(batch.status).to eq("failed")
    expect(batch.error_message).to eq("RuntimeError: kaboom")
    expect(batch.started_at).to be_present
    expect(batch.finished_at).to be_present
  end

  %w[processing completed failed].each do |status|
    it "does not rerun a #{status} batch" do
      started_at = 1.hour.ago
      batch = BatchRun.create!(
        kind: "bulk_allocation", total_count: 1, status: status,
        started_at: started_at, finished_at: 30.minutes.ago, success_count: 7
      )

      # run_batch が走れば success_count が1に上書きされ、例外も上がる
      expect {
        TestJobs::ExplodingJob.perform_now(batch.id)
      }.not_to raise_error

      batch.reload
      expect(batch.status).to eq(status)
      expect(batch.success_count).to eq(7)
      expect(batch.started_at).to be_within(1.second).of(started_at)
    end
  end

  it "a missing batch run raises and records nothing" do
    expect {
      TestJobs::FinishingJob.perform_now(999_999)
    }.to raise_error(ActiveRecord::RecordNotFound)
    expect(BatchRun.where(status: "failed").count).to eq(0)
  end
end
