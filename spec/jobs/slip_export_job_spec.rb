# frozen_string_literal: true

require "rails_helper"
require "tmpdir"
require "fileutils"

# 伝票出力ジョブ: 箱割り番号ごとにPDFを保存先フォルダへ書き出し、exported_at をセットする
RSpec.describe SlipExportJob do
  # 出力フォルダ名の日付は実行時刻で決まるため、深夜0時跨ぎで期待値がずれないよう固定する
  around { |example| travel_to(Time.zone.local(2026, 12, 12, 12, 0, 0)) { example.run } }
  before do
    @dir = Dir.mktmpdir("slip_exports")
    @previous_env = ENV["SLIP_EXPORT_DIR"]
    ENV["SLIP_EXPORT_DIR"] = @dir
  end

  after do
    if @previous_env
      ENV["SLIP_EXPORT_DIR"] = @previous_env
    else
      ENV.delete("SLIP_EXPORT_DIR")
    end
    FileUtils.remove_entry(@dir) if @dir && File.exist?(@dir)
  end

  # 容積率50・数量3なら 2個+1個 の2箱になる
  def packed_run(number:, quantity:, volume_rate: nil)
    product = create_stocked_product(
      code: "EXP-#{number}", quantity: 100, shelf: shelves(:a001_001),
      name: "出力用商品", volume_rate: volume_rate
    )[:product]
    order = create_order_with_line(
      order_number: number, product: product, quantity: quantity,
      recipient_name: "出力太郎", recipient_address: "東京都千代田区1-1-1",
      delivery_date: Date.new(2026, 12, 24), status: "pending"
    )
    Orders::OrderAllocator::Allocate.new(order, warehouse: warehouses(:main)).call
    Shipping::BoxPacker.new(order.reload).call
    order.reload.shipment_boxes.first.packing_run
  end

  def export_batch(run_ids)
    BatchRun.create!(
      kind: "slip_export", total_count: run_ids.size,
      input: { packing_run_ids: run_ids }
    )
  end

  it "writes per-slip and combined PDFs under date/run folders and marks the run exported" do
    run = packed_run(number: "ORD-EXP-001", quantity: 3, volume_rate: 50)
    boxes = run.shipment_boxes.ordered
    expect(boxes.size).to eq(2)

    batch = export_batch([ run.id ])
    SlipExportJob.perform_now(batch.id)

    batch.reload
    expect(batch.status).to eq("completed")
    expect(batch.success_count).to eq(1)
    expect(batch.failure_count).to eq(0)
    expect(run.reload.exported?).to be_truthy

    run_dir = File.join(@dir, Date.current.strftime("%Y%m%d"), run.id.to_s)
    boxes.each do |box|
      path = File.join(run_dir, "#{box.slip_number}.pdf")
      expect(File.file?(path)).to be_truthy, "伝票ごとのPDFがあること: #{path}"
      expect(File.binread(path).start_with?("%PDF")).to be_truthy
    end
    combined = File.join(run_dir, "packing_#{run.id}_all.pdf")
    expect(File.file?(combined)).to be_truthy, "まとめPDFがあること"
    expect(File.binread(combined).start_with?("%PDF")).to be_truthy
    expect(File.binread(combined).scan(/\/Type\s*\/Page[^s]/).size).to eq(boxes.size),
                 "まとめPDFは箱ごとに1ページ"
  end

  it "a missing run is recorded as a failure and the batch still completes" do
    batch = export_batch([ 999_999 ])
    SlipExportJob.perform_now(batch.id)

    batch.reload
    expect(batch.status).to eq("completed")
    expect(batch.success_count).to eq(0)
    expect(batch.failure_count).to eq(1)
    expect(batch.details.first["ok"]).to eq(false)
  end

  it "an already exported run is skipped and keeps its exported_at" do
    run = packed_run(number: "ORD-EXP-002", quantity: 1)
    exported_at = 1.day.ago.change(usec: 0)
    run.update!(exported_at: exported_at)

    batch = export_batch([ run.id ])
    SlipExportJob.perform_now(batch.id)

    batch.reload
    expect(batch.success_count).to eq(0)
    expect(batch.failure_count).to eq(1)
    expect(run.reload.exported_at.to_i).to eq(exported_at.to_i)
  end

  # 委譲検証: PDF出力自体は Shipping::SlipExporter のspecで担保し、ジョブは対象選定と
  # 結果集計、サービスへの委譲だけを検証する
  it "delegates export to Shipping::SlipExporter and records the slip count" do
    run = PackingRun.create!
    batch = export_batch([ run.id ])
    exporter = instance_double(Shipping::SlipExporter)
    allow(exporter).to receive(:call).and_return(3)
    exporter_class = class_double(Shipping::SlipExporter)
    allow(exporter_class).to receive(:new).and_return(exporter)
    allow(SlipExportJob).to receive(:exporter_class).and_return(exporter_class)

    SlipExportJob.perform_now(batch.id)

    expect(exporter_class).to have_received(:new).with(run)
    expect(exporter).to have_received(:call)
    batch.reload
    expect(batch.success_count).to eq(1)
    expect(batch.details.first["reason"]).to eq("3枚の伝票を出力しました")
  end
end
