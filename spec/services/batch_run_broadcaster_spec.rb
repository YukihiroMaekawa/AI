# frozen_string_literal: true

require "rails_helper"

# BatchRunBroadcaster の配信内容と、状態遷移の発火点
# （BatchStarter の受付、BatchJob の処理中・完了・失敗）のテスト。
# テストアダプタで配信の有無とペイロードを検証する（Redis は使わない）。
RSpec.describe BatchRunBroadcaster do
  # テストアダプタは配信を example 間で保持し続ける。フィクスチャ再投入で
  # BatchRun の id が再利用されると、別 example の配信が同じ id で混ざるため、
  # 各 example の前に消しておく
  before { ActionCable.server.pubsub.clear_messages("batch_runs") }

  def broadcast_payloads
    # テストアダプタは配信を JSON 文字列で保持する
    ActionCable.server.pubsub.broadcasts("batch_runs").map { |raw| JSON.parse(raw).with_indifferent_access }
  end

  def payloads_for(batch)
    broadcast_payloads.select { |payload| payload[:batch][:id] == batch.id }
  end

  it "broadcasts the serialized batch (with details) to the batch_runs stream" do
    batch = BatchRun.create!(kind: "bulk_allocation", total_count: 3)

    expect {
      described_class.call(batch)
    }.to have_broadcasted_to("batch_runs")

    payload = payloads_for(batch).last
    expect(payload[:batch][:status]).to eq("queued")
    expect(payload[:batch][:kind_label]).to eq("一括引当")
    expect(payload[:batch][:details]).to eq([])
  end

  it "does not raise when broadcasting fails" do
    batch = BatchRun.create!(kind: "bulk_allocation", total_count: 1)
    allow(ActionCable.server).to receive(:broadcast).and_raise(Redis::ConnectionError, "refused")

    expect { described_class.call(batch) }.not_to raise_error
  end

  it "broadcasts through the injected cable server" do
    batch = BatchRun.create!(kind: "bulk_allocation", total_count: 1)
    cable = instance_double(ActionCable::Server::Base)
    allow(cable).to receive(:broadcast)

    described_class.new(cable: cable).call(batch)

    expect(cable).to have_received(:broadcast) do |stream, payload|
      expect(stream).to eq("batch_runs")
      expect(payload[:batch][:id]).to eq(batch.id)
    end
  end

  it "does not raise when the injected cable server fails" do
    batch = BatchRun.create!(kind: "bulk_allocation", total_count: 1)
    cable = instance_double(ActionCable::Server::Base)
    allow(cable).to receive(:broadcast).and_raise(Redis::ConnectionError, "refused")

    expect { described_class.new(cable: cable).call(batch) }.not_to raise_error
  end

  describe "発火点" do
    it "BatchStarter broadcasts through the injected broadcaster" do
      broadcaster = instance_double(BatchRunBroadcaster)
      allow(broadcaster).to receive(:call)

      batch = BatchStarter.call(kind: "bulk_allocation", job: TestJobs::FinishingJob,
                                  total_count: 2, broadcaster: broadcaster)

      expect(broadcaster).to have_received(:call).with(batch)
    end

    it "BatchStarter broadcasts the queued batch on creation" do
      batch = BatchStarter.call(kind: "bulk_allocation", job: TestJobs::FinishingJob, total_count: 2)

      statuses = payloads_for(batch).map { |payload| payload[:batch][:status] }
      expect(statuses).to include("queued")
    end

    it "job execution broadcasts processing then completed" do
      batch = BatchRun.create!(kind: "bulk_allocation", total_count: 1)

      TestJobs::FinishingJob.perform_now(batch.id)

      statuses = payloads_for(batch).map { |payload| payload[:batch][:status] }
      expect(statuses).to eq(%w[processing completed])
    end

    it "job failure broadcasts failed" do
      batch = BatchRun.create!(kind: "bulk_allocation", total_count: 1)

      expect { TestJobs::ExplodingJob.perform_now(batch.id) }.to raise_error("kaboom")

      statuses = payloads_for(batch).map { |payload| payload[:batch][:status] }
      expect(statuses.last).to eq("failed")
    end
  end
end
