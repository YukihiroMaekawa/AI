# frozen_string_literal: true

require "test_helper"

class BoxPackingJobTest < ActiveJob::TestCase
  test "packs allocated orders and records per-order results on the batch" do
    order = create_order_with_line(
      order_number: "ORD-JOB-801", product: products(:one), quantity: 3,
      recipient_name: "一括太郎", recipient_address: "東京都",
      delivery_date: Date.new(2026, 12, 24), status: "pending"
    )
    OrderAllocator.new(order, warehouse: warehouses(:main)).allocate!
    batch = BatchRun.create!(
      kind: "box_packing", total_count: 2,
      input: { order_ids: [ order.id, orders(:ord_001).id ] } # ord_001 は未引当なので対象外
    )

    BoxPackingJob.perform_now(batch.id)

    batch.reload
    assert_equal "completed", batch.status
    assert_equal 1, batch.success_count
    assert_equal "packed", order.reload.status
    assert_equal 1, order.shipment_boxes.count
  end

  test "all orders in one bulk run share a single packing run" do
    orders = %w[ORD-JOB-802 ORD-JOB-803].map do |number|
      order = create_order_with_line(
        order_number: number, product: products(:one), quantity: 2,
        recipient_name: "一括太郎", recipient_address: "東京都",
        delivery_date: Date.new(2026, 12, 24), status: "pending"
      )
      OrderAllocator.new(order, warehouse: warehouses(:main)).allocate!
      order
    end
    batch = BatchRun.create!(
      kind: "box_packing", total_count: 2,
      input: { order_ids: orders.map(&:id) }
    )

    assert_difference "PackingRun.count", 1 do
      BoxPackingJob.perform_now(batch.id)
    end

    runs = orders.flat_map { |o| o.reload.shipment_boxes.map(&:packing_run) }.uniq
    assert_equal 1, runs.size
    assert_equal 2, runs.first.orders_count
  end
end
