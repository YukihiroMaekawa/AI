# frozen_string_literal: true

require "rails_helper"

RSpec.describe BulkAllocationJob do
  it "allocates pending orders and records per-order results on the batch" do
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
    expect(batch.status).to eq("completed")
    expect(batch.success_count).to eq(1)
    expect(batch.failure_count).to eq(1)
    expect(batch.started_at).to be_present
    expect(batch.finished_at).to be_present
    expect(orders(:ord_001).reload.status).to eq("allocated")
    expect(big.reload.status).to eq("pending")
    failure = batch.details.find { |d| !d["ok"] }
    expect(failure["label"]).to eq("ORD-JOB-902")
    expect(failure["reason"]).to include("在庫が不足")
  end

  it "nonexistent orders are out of scope and the batch still completes" do
    batch = BatchRun.create!(kind: "bulk_allocation", total_count: 1, input: { order_ids: [ 999_999 ] })
    # 対象が存在しない場合は全件対象外として完了する（例外にはならない）。
    # バッチ自体が失敗する経路は BatchJob のスペックで担保する
    BulkAllocationJob.perform_now(batch.id)
    expect(batch.reload.status).to eq("completed")
    expect(batch.success_count).to eq(0)
  end
end
