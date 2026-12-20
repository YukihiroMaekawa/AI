# frozen_string_literal: true

require "rails_helper"

# 箱割り画面（PackingListController）の一覧表示と個別箱割り・取消の統合テスト。
RSpec.describe "Packing list" do
  def allocated_order(number, quantity: 2)
    create_allocated_order(
      order_number: number, product: products(:one), quantity: quantity,
      recipient_name: "箱割り太郎", recipient_address: "東京都千代田区1-1-1",
      delivery_date: Date.new(2026, 12, 20), status: "pending"
    )
  end

  it "index lists allocated orders without boxes and packed orders with boxes" do
    allocated_order("ORD-PK-001")
    packed = allocated_order("ORD-PK-002")
    Shipping::BoxPacker.new(packed).call
    slip_number = packed.reload.shipment_boxes.first.slip_number

    get packings_path
    expect(response).to have_http_status(:success)
    expect(response.body).to include('"component":"packings/index"')
    expect(response.body).to include('"order_number":"ORD-PK-001"')
    expect(response.body).to include('"boxes":[]')
    expect(response.body).to include('"packable":true')
    expect(response.body).to include('"order_number":"ORD-PK-002"')
    expect(response.body).to include('"packable":false')
    expect(response.body).to include(slip_number)
  end

  it "does not list ticket orders for physical packing" do
    ticket = create_ticket_product(code: "PACK-TICKET")
    order = create_order_with_line(order_number: "ORD-PACK-TICKET", product: ticket,
                                   quantity: 1, status: "allocated")

    get packings_path

    expect(response).to have_http_status(:success)
    expect(inertia_props.fetch("orders").map { |item| item["id"] }).not_to include(order.id)
  end

  it "pack action packs an allocated order and reports it" do
    order = allocated_order("ORD-PK-003")

    post pack_packing_path(order)
    expect(response).to redirect_to(packings_path)
    expect(order.reload.status).to eq("packed")
    follow_redirect!
    expect(response.body).to include('"packed":["ORD-PK-003"]')
  end

  it "pack action reports failure for a pending order" do
    post pack_packing_path(orders(:ord_001))
    expect(response).to redirect_to(packings_path)
    expect(orders(:ord_001).reload.status).to eq("pending")
    follow_redirect!
    expect(response.body).to include('"failed":[{"order_number":"ORD-2026-001"')
    expect(response.body).to include("引当済みの注文のみ箱割りできます")
  end

  it "unpack action returns a packed order to allocated" do
    order = allocated_order("ORD-PK-004")
    Shipping::BoxPacker.new(order).call

    post unpack_packing_path(order)
    expect(response).to redirect_to(packings_path)
    expect(order.reload.status).to eq("allocated")
    expect(order.shipment_boxes.count).to eq(0)
  end

  it "unpack action rejects an order that is not packed" do
    order = allocated_order("ORD-PK-005")

    post unpack_packing_path(order)
    expect(response).to redirect_to(packings_path)
    expect(order.reload.status).to eq("allocated")
    follow_redirect!
    expect(response.body).to include("箱割り済みの注文のみ取り消せます")
  end

  it "index lists partially_shipped orders with boxes but without unpack" do
    product = create_stocked_product(code: "PK-PS", quantity: 100, volume_rate: 20,
                                     shelf: shelves(:a001_001))[:product]
    order = create_order_with_line(order_number: "ORD-PK-006", product: product, quantity: 6)
    Orders::OrderAllocator::Allocate.new(order, warehouse: warehouses(:main)).call
    Shipping::BoxPacker.new(order.reload).call
    order.allocations.update_all(inspected_at: Time.current)
    Shipping::BoxShipper.new(order.shipment_boxes.ordered.first).call
    expect(order.reload.status).to eq("partially_shipped")

    get packings_path
    expect(response).to have_http_status(:success)
    expect(response.body).to include('"order_number":"ORD-PK-006"')
    expect(response.body).to include('"status":"partially_shipped"')
    expect(response.body).to include('"status_label":"一部出荷済み"')
    expect(response.body).to include('"unpackable":false')

    post unpack_packing_path(order)
    expect(response).to redirect_to(packings_path)
    expect(order.reload.status).to eq("partially_shipped")
    follow_redirect!
    expect(response.body).to include("出庫済みの箱があるため箱割りを取り消せません")
  end

  # 一括箱割りの入口: バッチ履歴を作ってジョブを投入し、バッチ詳細へ送る。
  # ジョブ投入の検証は webhook 系スペックと同じく queue_adapter を :test に
  # 差し替えて enqueued_jobs を見る（通常は GoodJob が DB に積むだけ）
  describe "bulk pack" do
    include ActiveJob::TestHelper

    before do
      @original_adapter = ActiveJob::Base.queue_adapter
      ActiveJob::Base.queue_adapter = :test
    end

    after do
      ActiveJob::Base.queue_adapter = @original_adapter
    end

    it "creates a box_packing batch run, enqueues the job and redirects to the batch" do
      orders = [ allocated_order("ORD-PK-101"), allocated_order("ORD-PK-102") ]
      clear_enqueued_jobs
      batch = nil
      expect {
        post bulk_pack_packings_path, params: { order_ids: orders.map(&:id) }
        batch = BatchRun.last
      }.to change { BatchRun.count }.by(1)
      expect(response).to redirect_to(batch_run_path(batch))
      expect(batch.kind).to eq("box_packing")
      expect(batch.total_count).to be_nil
      expect(batch.input["order_ids"]).to eq(orders.map(&:id))
      box_packing_jobs = enqueued_jobs.select { |job| job["job_class"] == "BoxPackingJob" }
      expect(box_packing_jobs.map { |job| job["job_class"] }).to eq([ "BoxPackingJob" ])
      expect(box_packing_jobs.last["arguments"]).to eq([ batch.id ])
      # ワーカー未実行の間はまだ箱割りされない
      expect(orders.map { |order| order.reload.status }).to eq(%w[allocated allocated])
    end

    it "with an empty order_ids still creates a batch" do
      clear_enqueued_jobs
      batch = nil
      expect {
        post bulk_pack_packings_path, params: { order_ids: [] }
        batch = BatchRun.last
      }.to change { BatchRun.count }.by(1)
      expect(response).to redirect_to(batch_run_path(batch))
      expect(batch.kind).to eq("box_packing")
      # 空配列はフォーム送信で [""] になり to_i で 0 になるため、現行挙動では
      # order_ids [0] のバッチが作られる（ジョブ側では対象外になる。対象件数は実行時に書く）
      expect(batch.total_count).to be_nil
      expect(batch.input["order_ids"]).to eq([ 0 ])
      box_packing_jobs = enqueued_jobs.select { |job| job["job_class"] == "BoxPackingJob" }
      expect(box_packing_jobs.map { |job| job["job_class"] }).to eq([ "BoxPackingJob" ])
      expect(box_packing_jobs.last["arguments"]).to eq([ batch.id ])
    end

    it "without order_ids still creates a zero-count batch" do
      clear_enqueued_jobs
      batch = nil
      expect {
        post bulk_pack_packings_path
        batch = BatchRun.last
      }.to change { BatchRun.count }.by(1)
      expect(response).to redirect_to(batch_run_path(batch))
      expect(batch.kind).to eq("box_packing")
      expect(batch.total_count).to be_nil
      expect(batch.input["order_ids"]).to eq([])
      box_packing_jobs = enqueued_jobs.select { |job| job["job_class"] == "BoxPackingJob" }
      expect(box_packing_jobs.map { |job| job["job_class"] }).to eq([ "BoxPackingJob" ])
      expect(box_packing_jobs.last["arguments"]).to eq([ batch.id ])
    end
  end

  it "index issues a constant number of queries regardless of order count" do
    stocked = create_stocked_product(code: "PK-N1", quantity: 100_000)
    5.times do |i|
      create_allocated_order(order_number: "ORD-PK-N1-A#{i}", product: stocked[:product],
                             quantity: 2, warehouse: stocked[:warehouse],
                             delivery_date: Date.new(2026, 12, 20))
      create_packed_order(order_number: "ORD-PK-N1-K#{i}", product: stocked[:product],
                          quantity: 2, warehouse: stocked[:warehouse],
                          delivery_date: Date.new(2026, 12, 20))
    end

    queries = count_sql_queries { get packings_path }
    expect(response).to have_http_status(:success)
    expect(response.body).to include('"order_number":"ORD-PK-N1-K4"')
    # 一括読み込みにより注文件数によらず一定（顧客・商品戸籍・箱内同梱物の先読み、
    # ログイン判定、ページングの総件数カウントを含む）。注文・箱ごとのクエリ（N+1）が
    # 再発すると、この規模でも上限を超える
    expect(queries).to be <= 20, "クエリ数が多すぎます（#{queries}件）: N+1 が再発している可能性があります"
  end
end
