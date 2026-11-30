# frozen_string_literal: true

require "test_helper"

class AllocationListIntegrationTest < ActionDispatch::IntegrationTest
  test "index renders with pending and allocated orders" do
    get allocations_path
    assert_response :success
    assert_match '"component":"allocations/index"', response.body
    # fixtures: ord_001 (pending, product one, qty 3)
    assert_match '"order_number":"ORD-2026-001"', response.body
    assert_match '"sufficient":true', response.body
  end

  test "pending order with insufficient stock is flagged" do
    create_order_with_line(
      order_number: "ORD-LIST-900", product: products(:one), quantity: 999,
      recipient_name: "大量太郎", recipient_address: "東京都",
      delivery_date: Date.new(2026, 12, 22), status: "pending"
    )
    get allocations_path
    assert_match '"order_number":"ORD-LIST-900"', response.body
    assert_match '"sufficient":false', response.body
  end

  test "allocated orders appear with allocated location lines" do
    order = create_order_with_line(
      order_number: "ORD-LIST-901", product: products(:one), quantity: 25,
      recipient_name: "引当花子", recipient_address: "大阪府",
      delivery_date: Date.new(2026, 12, 23), status: "pending"
    )
    OrderAllocator.new(order, warehouse: warehouses(:main)).allocate!
    get allocations_path
    assert_match '"order_number":"ORD-LIST-901"', response.body
    assert_no_match(/"slip_number"/, response.body)
    # 25個は棚001（10個）と棚002（15個）に按分される
    assert_match '"location_label":"A001 第1倉庫","shelf_label":"棚001","quantity":10', response.body
    assert_match '"location_label":"A001 第1倉庫","shelf_label":"棚002","quantity":15', response.body
  end

  test "allocate action allocates a single order from the list" do
    order = orders(:ord_001)
    post allocate_allocation_path(order)
    assert_redirected_to allocations_path
    assert_equal "allocated", order.reload.status
    follow_redirect!
    assert_match '"allocated":["ORD-2026-001"]', response.body
  end

  test "allocate action reports failure when stock is insufficient" do
    order = create_order_with_line(
      order_number: "ORD-LIST-904", product: products(:one), quantity: 999,
      recipient_name: "大量太郎", recipient_address: "東京都",
      delivery_date: Date.new(2026, 12, 26), status: "pending"
    )
    post allocate_allocation_path(order)
    assert_redirected_to allocations_path
    assert_equal "pending", order.reload.status
    assert_equal 0, order.allocations.count
    follow_redirect!
    assert_match '"failed":[{"order_number":"ORD-LIST-904"', response.body
    assert_match "在庫が不足しています", response.body
  end

  test "release action reports failure for a pending order" do
    post release_allocation_path(orders(:ord_001))
    assert_redirected_to allocations_path
    assert_equal "pending", orders(:ord_001).reload.status
    follow_redirect!
    assert_match '"failed":[{"order_number":"ORD-2026-001"', response.body
    assert_match "引当済みの注文のみ取り消せます", response.body
  end

  test "release action cancels an allocation from the list" do
    order = create_order_with_line(
      order_number: "ORD-LIST-903", product: products(:one), quantity: 5,
      recipient_name: "取消太郎", recipient_address: "東京都",
      delivery_date: Date.new(2026, 12, 25), status: "pending"
    )
    OrderAllocator.new(order, warehouse: warehouses(:main)).allocate!
    assert_equal "allocated", order.reload.status

    post release_allocation_path(order)
    assert_redirected_to allocations_path
    assert_equal "pending", order.reload.status
    assert_equal 0, order.allocations.count
    follow_redirect!
    assert_match "ORD-LIST-903 の引当を取り消しました", response.body
  end

  test "bulk allocate enqueues a batch run and redirects to its page" do
    big = create_order_with_line(
      order_number: "ORD-LIST-902", product: products(:one), quantity: 999,
      recipient_name: "大量太郎", recipient_address: "東京都",
      delivery_date: Date.new(2026, 12, 24), status: "pending"
    )
    batch = nil
    assert_difference "BatchRun.count", 1 do
      post bulk_allocate_allocations_path, params: { order_ids: [ orders(:ord_001).id, big.id ] }
      batch = BatchRun.last
    end
    assert_redirected_to batch_run_path(batch)
    assert_equal "bulk_allocation", batch.kind
    assert_equal 2, batch.total_count
    # ワーカー未実行の間はまだ引当されない
    assert_equal "pending", orders(:ord_001).reload.status
  end

  test "index issues a constant number of queries regardless of order count" do
    stocked = create_stocked_product(code: "LIST-N1", quantity: 100_000)
    5.times do |i|
      create_order_with_line(order_number: "ORD-LIST-N1-P#{i}", product: stocked[:product],
                             quantity: 2, delivery_date: Date.new(2026, 12, 27))
      create_allocated_order(order_number: "ORD-LIST-N1-A#{i}", product: stocked[:product],
                             quantity: 2, warehouse: stocked[:warehouse],
                             delivery_date: Date.new(2026, 12, 27))
    end

    queries = count_sql_queries { get allocations_path }
    assert_response :success
    assert_match '"order_number":"ORD-LIST-N1-A4"', response.body
    # 一括読み込みにより注文件数によらず一定（実測12件）。
    # 注文ごとのクエリ（N+1）が再発すると、この規模でも50件を超える
    assert_operator queries, :<=, 20, "クエリ数が多すぎます（#{queries}件）: N+1 が再発している可能性があります"
  end
end
