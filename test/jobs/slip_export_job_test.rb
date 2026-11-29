# frozen_string_literal: true

require "test_helper"
require "tmpdir"
require "fileutils"

# 伝票出力ジョブ: 箱割り番号ごとにPDFを保存先フォルダへ書き出し、exported_at をセットする
class SlipExportJobTest < ActiveJob::TestCase
  setup do
    @dir = Dir.mktmpdir("slip_exports")
    @previous_env = ENV["SLIP_EXPORT_DIR"]
    ENV["SLIP_EXPORT_DIR"] = @dir
  end

  teardown do
    if @previous_env
      ENV["SLIP_EXPORT_DIR"] = @previous_env
    else
      ENV.delete("SLIP_EXPORT_DIR")
    end
    FileUtils.remove_entry(@dir) if @dir && File.exist?(@dir)
  end

  # 容積率50・数量3なら 2個+1個 の2箱になる
  def packed_run(number:, quantity:, volume_rate: nil)
    product = Product.create!(code: "EXP-#{number}", name: "出力用商品", category: "テスト",
                              weight_grams: 100, packing_type: "small", volume_rate: volume_rate)
    Stock.create!(product: product, shelf: shelves(:a001_001), quantity: 100)
    order = create_order_with_line(
      order_number: number, product: product, quantity: quantity,
      recipient_name: "出力太郎", recipient_address: "東京都千代田区1-1-1",
      delivery_date: Date.new(2026, 12, 24), status: "pending"
    )
    OrderAllocator.new(order, warehouse: warehouses(:main)).allocate!
    BoxPacker.new(order.reload).pack!
    order.reload.shipment_boxes.first.packing_run
  end

  def export_batch(run_ids)
    BatchRun.create!(
      kind: "slip_export", total_count: run_ids.size,
      input: { packing_run_ids: run_ids }
    )
  end

  test "writes per-slip and combined PDFs under date/run folders and marks the run exported" do
    run = packed_run(number: "ORD-EXP-001", quantity: 3, volume_rate: 50)
    boxes = run.shipment_boxes.ordered
    assert_equal 2, boxes.size

    batch = export_batch([ run.id ])
    SlipExportJob.perform_now(batch.id)

    batch.reload
    assert_equal "completed", batch.status
    assert_equal 1, batch.success_count
    assert_equal 0, batch.failure_count
    assert run.reload.exported?

    run_dir = File.join(@dir, Date.current.strftime("%Y%m%d"), run.id.to_s)
    boxes.each do |box|
      path = File.join(run_dir, "#{box.slip_number}.pdf")
      assert File.file?(path), "伝票ごとのPDFがあること: #{path}"
      assert File.binread(path).start_with?("%PDF")
    end
    combined = File.join(run_dir, "packing_#{run.id}_all.pdf")
    assert File.file?(combined), "まとめPDFがあること"
    assert File.binread(combined).start_with?("%PDF")
    assert_equal boxes.size, File.binread(combined).scan(/\/Type\s*\/Page[^s]/).size,
                 "まとめPDFは箱ごとに1ページ"
  end

  test "a missing run is recorded as a failure and the batch still completes" do
    batch = export_batch([ 999_999 ])
    SlipExportJob.perform_now(batch.id)

    batch.reload
    assert_equal "completed", batch.status
    assert_equal 0, batch.success_count
    assert_equal 1, batch.failure_count
    assert_equal false, batch.details.first["ok"]
  end

  test "an already exported run is skipped and keeps its exported_at" do
    run = packed_run(number: "ORD-EXP-002", quantity: 1)
    exported_at = 1.day.ago.change(usec: 0)
    run.update!(exported_at: exported_at)

    batch = export_batch([ run.id ])
    SlipExportJob.perform_now(batch.id)

    batch.reload
    assert_equal 0, batch.success_count
    assert_equal 1, batch.failure_count
    assert_equal exported_at.to_i, run.reload.exported_at.to_i
  end
end
