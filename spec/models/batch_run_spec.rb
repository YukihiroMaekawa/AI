# frozen_string_literal: true

require "rails_helper"

RSpec.describe BatchRun do
  it "start! moves the run to processing and records started_at" do
    run = BatchRun.create!(kind: "bulk_allocation")
    expect(run.status).to eq("queued")
    expect(run.running?).to be_truthy
    expect(run.started_at).to be_nil

    run.start!

    expect(run.reload.status).to eq("processing")
    expect(run.started_at).to be_present
    expect(run.running?).to be_truthy
  end

  context "finish!" do
    before do
      @details = [
        { "label" => "ORD-1", "ok" => true },
        { "label" => "ORD-2", "ok" => false, "reason" => "在庫不足" }
      ]
      @run = BatchRun.create!(kind: "csv_import", total_count: 5)
      @run.start!
      @run.finish!(success_count: 4, failure_count: 1, details: @details)
      @run.reload
    end

    it "completes the run with the counts and details" do
      expect(@run.status).to eq("completed")
      expect(@run.total_count).to eq(5)
      expect(@run.success_count).to eq(4)
      expect(@run.failure_count).to eq(1)
      expect(@run.details).to eq(@details)
    end

    it "records finished_at and stops running" do
      expect(@run.finished_at).to be_present
      expect(@run.running?).to be_falsey
      expect(@run.duration_seconds).to be >= 0
    end
  end

  it "fail! marks the run as failed with the error message and finished_at" do
    run = BatchRun.create!(kind: "box_packing")
    run.start!

    run.fail!(RuntimeError.new("boom"))

    run.reload
    expect(run.status).to eq("failed")
    expect(run.error_message).to eq("RuntimeError: boom")
    expect(run.finished_at).to be_present
    expect(run.running?).to be_falsey
  end

  it "kind and status must be known values" do
    expect(BatchRun.new(kind: "unknown_kind").valid?).to be_falsey
    expect(BatchRun.new(kind: "bulk_allocation", status: "unknown").valid?).to be_falsey
    expect(BatchRun.new(kind: "slip_export").valid?).to be_truthy
  end

  it "labels return the Japanese names for kind and status" do
    run = BatchRun.new(kind: "csv_import", status: "processing")
    expect(run.kind_label).to eq("注文CSV取り込み")
    expect(run.status_label).to eq("処理中")
  end

  it "inbound_csv_import is a known kind with a Japanese label" do
    run = BatchRun.new(kind: "inbound_csv_import")
    expect(run.valid?).to be_truthy
    expect(run.kind_label).to eq("入庫予定CSV取り込み")
  end

  it "does not copy payload/details/input/error_message into audit logs" do
    secret_csv = "order_number,recipient_name,recipient_address\nORD-1,秘密の氏名,秘密の住所"
    run = nil
    AuditContext.set(channel: "screen", feature: "orders", action: "import_csv") do
      run = BatchRun.create!(
        kind: "csv_import", total_count: 1,
        payload: secret_csv, input: { "note" => "秘密の入力" }
      )
      run.finish!(
        success_count: 0, failure_count: 1,
        details: [ { "label" => "ORD-1", "ok" => false, "reason" => "秘密の理由" } ]
      )
      run.fail!(RuntimeError.new("秘密のエラー"))
    end

    logs = AuditLog.where(subject_type: "BatchRun", subject_id: run.id)
    expect(logs).to be_present
    logs.each do |log|
      expect(log.field_changes.keys)
        .not_to include("payload", "details", "input", "error_message")
      expect(log.field_changes.to_s).not_to include("秘密")
    end
    # 種別・状態・件数は従来どおり残る
    expect(logs.map { |log| log.field_changes["status"]&.last })
      .to include("queued", "completed", "failed")
  end

  it "total_count is nil until recorded at runtime, and the label hides it" do
    run = BatchRun.create!(kind: "bulk_allocation")
    expect(run.total_count).to be_nil
    expect(run.total_count_label).to eq("-")

    run.record_total_count!(3)

    expect(run.reload.total_count).to eq(3)
    expect(run.total_count_label).to eq("3")
  end

  it "total_count must be a non-negative integer when present" do
    expect(BatchRun.new(kind: "bulk_allocation", total_count: -1).valid?).to be_falsey
    expect(BatchRun.new(kind: "bulk_allocation", total_count: 0).valid?).to be_truthy
  end

  it "duration_seconds is nil until the run has both timestamps" do
    run = BatchRun.create!(kind: "slip_export")
    expect(run.duration_seconds).to be_nil
    run.start!
    expect(run.reload.duration_seconds).to be_nil
  end
end
