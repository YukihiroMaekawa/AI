# frozen_string_literal: true

require "test_helper"
require "tmpdir"
require "fileutils"

# 業務フロー全体の通しテスト。
# 注文登録→引当→箱割り→伝票出力→検品→出庫 を実際の画面・バッチ経由で進め、
# 各ステップの状態遷移と、在庫数・引当済み数・商品単位集計（ProductStock）の
# 最終状態まで検証する。個別ステップのテストは各画面・サービスのテストにあるが、
# ステップ間の受け渡し（ステータス遷移や集計の追随）が改修で壊れても
# 検出できるよう、ここでは一連の流れを通しで担保する。
class BusinessFlowIntegrationTest < ActionDispatch::IntegrationTest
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

  test "order flows from registration to shipment with consistent stock state" do
    # 1. 注文登録（画面）: 商品A を 25個（在庫は棚 a_001 に10、a_002 に20）
    assert_difference [ "Order.count", "OrderLine.count" ], 1 do
      post orders_path, params: { order: {
        order_number: "ORD-FLOW-001",
        lines: [ { product_id: products(:one).id, quantity: 25 } ],
        recipient_name: "流れ太郎", recipient_address: "東京都千代田区1-1-1",
        recipient_phone: "", delivery_date: "2026-12-20", status: "pending"
      } }
    end
    order = Order.find_by!(order_number: "ORD-FLOW-001")
    assert_equal "pending", order.status

    # 2. 引当（画面・引当一覧の個別引当）: 若い棚から按分し、在庫数は減らない
    post allocate_allocation_path(order)
    assert_redirected_to allocations_path
    assert_equal "allocated", order.reload.status
    assert_equal warehouses(:main), order.warehouse
    assert_equal 10, stocks(:a_001).reload.allocated_quantity
    assert_equal 15, stocks(:a_002).reload.allocated_quantity
    assert_equal 10, stocks(:a_001).quantity
    assert_equal 20, stocks(:a_002).quantity
    summary = product_stocks(:one).reload
    assert_equal 30, summary.quantity
    assert_equal 25, summary.allocated_quantity

    # 3. 箱割り（画面）: 伝票番号が箱ごとに採番される
    post pack_packing_path(order)
    assert_redirected_to packings_path
    assert_equal "packed", order.reload.status
    box = order.shipment_boxes.sole
    assert box.slip_number.present?
    run = box.packing_run
    assert run.present?

    # 4. 伝票出力（バッチ）: PDF が出力日/箱割り番号フォルダに書かれ、run が出力済みになる
    batch = BatchRun.create!(
      kind: "slip_export", total_count: 1,
      input: { packing_run_ids: [ run.id ] }
    )
    SlipExportJob.perform_now(batch.id)
    assert_equal "completed", batch.reload.status
    assert_equal 1, batch.success_count
    assert run.reload.exported_at.present?
    export_dir = File.join(@dir, Date.current.strftime("%Y%m%d"), run.id.to_s)
    assert File.exist?(File.join(export_dir, "#{box.slip_number}.pdf")),
           "伝票PDFが #{export_dir} に出力されていること"
    assert File.exist?(File.join(export_dir, "packing_#{run.id}_all.pdf")),
           "まとめPDFが出力されていること"

    # 5. 検品（画面・伝票QR→棚QRの2段照合）: 全明細が検品済みになる
    box.allocations.order(:id).each do |allocation|
      post inspection_check_shipment_box_path(box),
           params: { slip_code: allocation.qr_payload,
                     shelf_code: allocation.stock.shelf.qr_payload },
           as: :json
      assert_equal "ok", JSON.parse(response.body)["result"]
    end
    assert box.allocations.all? { |a| a.reload.inspected_at.present? }

    # 6. 出庫（画面）: 在庫数と引当済み数が両方減り、注文が出荷済みになる
    post ship_shipment_box_path(box)
    assert_redirected_to shipments_path
    assert_equal "shipped", order.reload.status
    assert_equal "shipped", box.reload.status
    assert_equal 0, stocks(:a_001).reload.quantity
    assert_equal 0, stocks(:a_001).allocated_quantity
    assert_equal 5, stocks(:a_002).reload.quantity
    assert_equal 0, stocks(:a_002).allocated_quantity
    summary = product_stocks(:one).reload
    assert_equal 5, summary.quantity
    assert_equal 0, summary.allocated_quantity
  end

  test "product stock aggregate stays consistent through allocate, release and shipment" do
    summary = product_stocks(:one)
    order_a = create_order_with_line(
      order_number: "ORD-FLOW-101", product: products(:one), quantity: 10
    )
    order_b = create_order_with_line(
      order_number: "ORD-FLOW-102", product: products(:one), quantity: 8
    )

    # 引当すると集計の引当済み数だけが増える
    OrderAllocator.new(order_a, warehouse: warehouses(:main)).allocate!
    assert_equal 30, summary.reload.quantity
    assert_equal 10, summary.allocated_quantity

    # 取消すると集計も元に戻る
    OrderAllocator.new(order_a.reload).release!
    assert_equal 30, summary.reload.quantity
    assert_equal 0, summary.allocated_quantity
    assert_equal 0, stocks(:a_001).reload.allocated_quantity

    # 別の注文を引当→箱割り→検品→出庫すると、在庫数・引当済み数・集計が揃って減る
    OrderAllocator.new(order_b, warehouse: warehouses(:main)).allocate!
    BoxPacker.new(order_b.reload).pack!
    box = order_b.shipment_boxes.sole
    box.allocations.update_all(inspected_at: Time.current)
    BoxShipper.new(box.reload).ship!

    assert_equal "shipped", order_b.reload.status
    assert_equal 2, stocks(:a_001).reload.quantity
    assert_equal 0, stocks(:a_001).allocated_quantity
    assert_equal 22, summary.reload.quantity
    assert_equal 0, summary.allocated_quantity
  end
end
