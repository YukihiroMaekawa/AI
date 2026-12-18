# frozen_string_literal: true

require "rails_helper"
require "tmpdir"
require "fileutils"

# 業務フロー全体の通しテスト。
# 注文登録→引当→箱割り→伝票出力→検品→出庫 を実際の画面・バッチ経由で進め、
# 各ステップの状態遷移と、在庫数・引当済み数・商品単位集計（ProductVariantStock）の
# 最終状態まで検証する。個別ステップのテストは各画面・サービスのテストにあるが、
# ステップ間の受け渡し（ステータス遷移や集計の追随）が改修で壊れても
# 検出できるよう、ここでは一連の流れを通しで担保する。
RSpec.describe "Business flow" do
  # 伝票出力フォルダ名の日付は実行時刻で決まるため、深夜0時跨ぎで期待値がずれないよう固定する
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

  it "order flows from registration to shipment with consistent stock state" do
    # 1. 注文登録（画面）: 商品A を 25個（在庫は棚 a_001 に10、a_002 に20）
    expect {
      expect {
        post orders_path, params: { order: {
          order_number: "ORD-FLOW-001", customer_id: customers(:cus_one).id, used_points: 0,
          lines: [ { product_variant_id: product_variants(:one).id, quantity: 25 } ],
          recipient_name: "流れ太郎", recipient_address: "東京都千代田区1-1-1",
          recipient_phone: "", delivery_date: "2026-12-20", status: "pending",
          payment_method: "credit_card"
        } }
      }.to change { OrderLine.count }.by(1)
    }.to change { Order.count }.by(1)
    order = Order.find_by!(order_number: "ORD-FLOW-001")
    expect(order.status).to eq("pending")

    # 2. 引当（画面・引当一覧の個別引当）: 若い棚から按分し、在庫数は減らない
    post allocate_allocation_path(order)
    expect(response).to redirect_to(allocations_path)
    expect(order.reload.status).to eq("allocated")
    expect(order.warehouse).to eq(warehouses(:main))
    expect(stocks(:a_001).reload.allocated_quantity).to eq(10)
    expect(stocks(:a_002).reload.allocated_quantity).to eq(15)
    expect(stocks(:a_001).quantity).to eq(10)
    expect(stocks(:a_002).quantity).to eq(20)
    summary = product_variant_stocks(:one).reload
    expect(summary.quantity).to eq(30)
    expect(summary.allocated_quantity).to eq(25)

    # 3. 箱割り（画面）: 伝票番号が箱ごとに採番される
    post pack_packing_path(order)
    expect(response).to redirect_to(packings_path)
    expect(order.reload.status).to eq("packed")
    box = order.shipment_boxes.sole
    expect(box.slip_number).to be_present
    run = box.packing_run
    expect(run).to be_present

    # 4. 伝票出力（バッチ）: PDF が出力日/箱割り番号フォルダに書かれ、run が出力済みになる
    batch = BatchRun.create!(
      kind: "slip_export", total_count: 1,
      input: { packing_run_ids: [ run.id ] }
    )
    SlipExportJob.perform_now(batch.id)
    expect(batch.reload.status).to eq("completed")
    expect(batch.success_count).to eq(1)
    expect(run.reload.exported_at).to be_present
    export_dir = File.join(@dir, Date.current.strftime("%Y%m%d"), run.id.to_s)
    expect(File.exist?(File.join(export_dir, "#{box.slip_number}.pdf"))).to be_truthy,
           "伝票PDFが #{export_dir} に出力されていること"
    expect(File.exist?(File.join(export_dir, "packing_#{run.id}_all.pdf"))).to be_truthy,
           "まとめPDFが出力されていること"

    # 5. 検品（画面・伝票QR→棚QRの2段照合）: 全明細が検品済みになる
    box.allocations.order(:id).each do |allocation|
      post inspection_check_shipment_box_path(box),
           params: { slip_code: allocation.qr_payload,
                     shelf_code: allocation.stock.shelf.qr_payload },
           as: :json
      expect(JSON.parse(response.body)["result"]).to eq("ok")
    end
    expect(box.allocations.size).to be_positive
    expect(box.allocations.all? { |a| a.reload.inspected_at.present? }).to be_truthy

    # 6. 出庫（画面）: 在庫数と引当済み数が両方減り、注文が出荷済みになる
    post ship_shipment_box_path(box)
    expect(response).to redirect_to(shipments_path)
    expect(order.reload.status).to eq("shipped")
    expect(box.reload.status).to eq("shipped")
    expect(stocks(:a_001).reload.quantity).to eq(0)
    expect(stocks(:a_001).allocated_quantity).to eq(0)
    expect(stocks(:a_002).reload.quantity).to eq(5)
    expect(stocks(:a_002).allocated_quantity).to eq(0)
    summary = product_variant_stocks(:one).reload
    expect(summary.quantity).to eq(5)
    expect(summary.allocated_quantity).to eq(0)
  end

  it "product stock aggregate stays consistent through allocate, release and shipment" do
    summary = product_variant_stocks(:one)
    order_a = create_order_with_line(
      order_number: "ORD-FLOW-101", product: products(:one), quantity: 10
    )
    order_b = create_order_with_line(
      order_number: "ORD-FLOW-102", product: products(:one), quantity: 8
    )

    # 引当すると集計の引当済み数だけが増える
    Orders::OrderAllocator::Allocate.new(order_a, warehouse: warehouses(:main)).call
    expect(summary.reload.quantity).to eq(30)
    expect(summary.allocated_quantity).to eq(10)

    # 取消すると集計も元に戻る
    Orders::OrderAllocator::Release.new(order_a.reload).call
    expect(summary.reload.quantity).to eq(30)
    expect(summary.allocated_quantity).to eq(0)
    expect(stocks(:a_001).reload.allocated_quantity).to eq(0)

    # 別の注文を引当→箱割り→検品→出庫すると、在庫数・引当済み数・集計が揃って減る
    Orders::OrderAllocator::Allocate.new(order_b, warehouse: warehouses(:main)).call
    Shipping::BoxPacker.new(order_b.reload).call
    box = order_b.shipment_boxes.sole
    box.allocations.update_all(inspected_at: Time.current)
    Shipping::BoxShipper.new(box.reload).call

    expect(order_b.reload.status).to eq("shipped")
    expect(stocks(:a_001).reload.quantity).to eq(2)
    expect(stocks(:a_001).allocated_quantity).to eq(0)
    expect(summary.reload.quantity).to eq(22)
    expect(summary.allocated_quantity).to eq(0)
  end
end
