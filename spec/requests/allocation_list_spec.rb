# frozen_string_literal: true

require "rails_helper"

RSpec.describe "Allocation list" do
  it "index renders with pending and allocated orders" do
    get allocations_path
    expect(response).to have_http_status(:success)
    expect(response.body).to include('"component":"allocations/index"')
    # fixtures: ord_001 (pending, product one, qty 3)
    expect(response.body).to include('"order_number":"ORD-2026-001"')
    expect(response.body).to include('"sufficient":true')
    expect(response.body).to include('"allocatable":true')
  end

  it "pending order with insufficient stock is flagged" do
    create_order_with_line(
      order_number: "ORD-LIST-900", product: products(:one), quantity: 999,
      recipient_name: "大量太郎", recipient_address: "東京都",
      delivery_date: Date.new(2026, 12, 22), status: "pending"
    )
    get allocations_path
    row = inertia_props.fetch("orders").find { |order| order["order_number"] == "ORD-LIST-900" }
    expect(row).to include("sufficient" => false, "allocatable" => false)
  end

  it "does not list ticket orders for inventory allocation" do
    ticket = create_ticket_product(code: "ALLOC-TICKET")
    order = create_order_with_line(order_number: "ORD-ALLOC-TICKET", product: ticket,
                                   quantity: 1, status: "pending")

    get allocations_path

    expect(response).to have_http_status(:success)
    expect(inertia_props.fetch("orders").map { |item| item["id"] }).not_to include(order.id)
  end

  it "allocated orders appear with allocated location lines" do
    order = create_order_with_line(
      order_number: "ORD-LIST-901", product: products(:one), quantity: 25,
      recipient_name: "引当花子", recipient_address: "大阪府",
      delivery_date: Date.new(2026, 12, 23), status: "pending"
    )
    Orders::OrderAllocator::Allocate.new(order, warehouse: warehouses(:main)).call
    get allocations_path
    expect(response.body).to include('"order_number":"ORD-LIST-901"')
    expect(response.body).not_to match(/"slip_number"/)
    # 25個は棚001（10個）と棚002（15個）に按分される
    expect(response.body).to include('"location_label":"A001 第1倉庫","shelf_label":"棚001","quantity":10')
    expect(response.body).to include('"location_label":"A001 第1倉庫","shelf_label":"棚002","quantity":15')
  end

  it "allocate action allocates a single order from the list" do
    order = orders(:ord_001)
    post allocate_allocation_path(order)
    expect(response).to redirect_to(allocations_path)
    expect(order.reload.status).to eq("allocated")
    follow_redirect!
    expect(response.body).to include('"allocated":["ORD-2026-001"]')
  end

  it "allocate action reports failure when stock is insufficient" do
    order = create_order_with_line(
      order_number: "ORD-LIST-904", product: products(:one), quantity: 999,
      recipient_name: "大量太郎", recipient_address: "東京都",
      delivery_date: Date.new(2026, 12, 26), status: "pending"
    )
    post allocate_allocation_path(order)
    expect(response).to redirect_to(allocations_path)
    expect(order.reload.status).to eq("pending")
    expect(order.allocations.count).to eq(0)
    follow_redirect!
    expect(response.body).to include('"failed":[{"order_number":"ORD-LIST-904"')
    expect(response.body).to include("在庫が不足しています")
  end

  it "release action reports failure for a pending order" do
    post release_allocation_path(orders(:ord_001))
    expect(response).to redirect_to(allocations_path)
    expect(orders(:ord_001).reload.status).to eq("pending")
    follow_redirect!
    expect(response.body).to include('"failed":[{"order_number":"ORD-2026-001"')
    expect(response.body).to include("引当済みの注文のみ取り消せます")
  end

  it "release action cancels an allocation from the list" do
    order = create_order_with_line(
      order_number: "ORD-LIST-903", product: products(:one), quantity: 5,
      recipient_name: "取消太郎", recipient_address: "東京都",
      delivery_date: Date.new(2026, 12, 25), status: "pending"
    )
    Orders::OrderAllocator::Allocate.new(order, warehouse: warehouses(:main)).call
    expect(order.reload.status).to eq("allocated")

    post release_allocation_path(order)
    expect(response).to redirect_to(allocations_path)
    expect(order.reload.status).to eq("pending")
    expect(order.allocations.count).to eq(0)
    follow_redirect!
    expect(response.body).to include("ORD-LIST-903 の引当を取り消しました")
  end

  it "bulk allocate enqueues a batch run and redirects to its page" do
    big = create_order_with_line(
      order_number: "ORD-LIST-902", product: products(:one), quantity: 999,
      recipient_name: "大量太郎", recipient_address: "東京都",
      delivery_date: Date.new(2026, 12, 24), status: "pending"
    )
    batch = nil
    expect {
      post bulk_allocate_allocations_path, params: { order_ids: [ orders(:ord_001).id, big.id ] }
      batch = BatchRun.last
    }.to change { BatchRun.count }.by(1)
    expect(response).to redirect_to(batch_run_path(batch))
    expect(batch.kind).to eq("bulk_allocation")
    expect(batch.total_count).to be_nil
    # ワーカー未実行の間はまだ引当されない
    expect(orders(:ord_001).reload.status).to eq("pending")
  end

  # 一覧は一括引当の処理順と同じく配送予定日の早い順（同日は登録順）
  it "index lists orders by delivery date, then registration order" do
    create_order_with_line(order_number: "ORD-LIST-920", product: products(:one), quantity: 1,
                           delivery_date: Date.new(2026, 12, 25), status: "pending")
    create_order_with_line(order_number: "ORD-LIST-921", product: products(:one), quantity: 1,
                           delivery_date: Date.new(2026, 12, 20), status: "pending")
    create_order_with_line(order_number: "ORD-LIST-922", product: products(:one), quantity: 1,
                           delivery_date: Date.new(2026, 12, 20), status: "pending")

    get allocations_path

    numbers = inertia_props.fetch("orders").map { |order| order["order_number"] }
    expect(numbers & %w[ORD-LIST-920 ORD-LIST-921 ORD-LIST-922])
      .to eq(%w[ORD-LIST-921 ORD-LIST-922 ORD-LIST-920])
  end

  it "index issues a constant number of queries regardless of order count" do
    stocked = create_stocked_product(code: "LIST-N1", quantity: 100_000)
    5.times do |i|
      create_order_with_line(order_number: "ORD-LIST-N1-P#{i}", product: stocked[:product],
                             quantity: 2, delivery_date: Date.new(2026, 12, 27))
      create_allocated_order(order_number: "ORD-LIST-N1-A#{i}", product: stocked[:product],
                             quantity: 2, warehouse: stocked[:warehouse],
                             delivery_date: Date.new(2026, 12, 27))
    end

    queries = count_sql_queries { get allocations_path }
    expect(response).to have_http_status(:success)
    expect(response.body).to include('"order_number":"ORD-LIST-N1-A4"')
    # 一括読み込みにより注文件数によらず一定（実測12件）。
    # 注文ごとのクエリ（N+1）が再発すると、この規模でも50件を超える
    expect(queries).to be <= 20, "クエリ数が多すぎます（#{queries}件）: N+1 が再発している可能性があります"
  end
end
