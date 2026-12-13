# frozen_string_literal: true

require "rails_helper"

# BatchStarter の契約: BatchRun の作成とジョブ投入を1トランザクションで行い、
# 受付を配信して作成したバッチを返す。ジョブ自体の振る舞いは各ジョブspec、
# 配信ペイロードは BatchRunBroadcaster のspecで担保する。
RSpec.describe BatchStarter do
  # ジョブ投入の検証は webhook 系スペックと同じく queue_adapter を :test に
  # 差し替えて行う（GoodJob へ実投入しない）
  before do
    @original_adapter = ActiveJob::Base.queue_adapter
    ActiveJob::Base.queue_adapter = :test
  end

  after do
    ActiveJob::Base.queue_adapter = @original_adapter
  end

  it "creates a queued batch run and enqueues the job with the batch id" do
    batch = nil

    expect {
      batch = described_class.start!(
        kind: "bulk_allocation", job: BulkAllocationJob, total_count: 2,
        input: { order_ids: [ 1, 2 ], warehouse_id: 3 }
      )
    }.to have_enqueued_job(BulkAllocationJob)

    expect(batch).to be_persisted
    expect(batch.status).to eq("queued")
    expect(batch.kind).to eq("bulk_allocation")
    expect(batch.total_count).to eq(2)
    expect(batch.input).to eq("order_ids" => [ 1, 2 ], "warehouse_id" => 3)
    expect(BulkAllocationJob).to have_been_enqueued.with(batch.id)
  end

  it "stores the payload for jobs that need it (CSV import)" do
    batch = described_class.start!(
      kind: "csv_import", job: CsvImportJob, total_count: 5, payload: "a,b\n1,2\n"
    )

    expect(batch.payload).to eq("a,b\n1,2\n")
    expect(CsvImportJob).to have_been_enqueued.with(batch.id)
  end

  it "broadcasts the queued batch so the batch list updates in realtime" do
    expect {
      described_class.start!(kind: "bulk_allocation", job: BulkAllocationJob, total_count: 1)
    }.to have_broadcasted_to("batch_runs")
  end

  it "rolls back the batch run when enqueueing fails" do
    failing_job = class_double(BulkAllocationJob)
    allow(failing_job).to receive(:perform_later).and_raise(StandardError, "queue down")

    expect {
      expect {
        described_class.start!(kind: "bulk_allocation", job: failing_job, total_count: 1)
      }.to raise_error(StandardError, "queue down")
    }.not_to change { BatchRun.count }
  end

  it "does not enqueue anything when the batch run is invalid" do
    expect {
      expect {
        described_class.start!(kind: "unknown_kind", job: BulkAllocationJob, total_count: 1)
      }.to raise_error(ActiveRecord::RecordInvalid)
    }.not_to have_enqueued_job(BulkAllocationJob)
  end
end
