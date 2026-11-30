# frozen_string_literal: true

require "test_helper"

class SlipExportsIntegrationTest < ActionDispatch::IntegrationTest
  def packed_run(number: "ORD-SE-001")
    order = create_order_with_line(
      order_number: number, product: products(:one), quantity: 2,
      recipient_name: "伝票太郎", recipient_address: "東京都千代田区1-1-1",
      delivery_date: Date.new(2026, 12, 20), status: "pending"
    )
    OrderAllocator.new(order, warehouse: warehouses(:main)).allocate!
    BoxPacker.new(order.reload).pack!
    order.reload.shipment_boxes.first.packing_run
  end

  test "index lists packing runs with box counts and export status" do
    run = packed_run

    get slip_exports_path
    assert_response :success
    assert_match '"component":"slip_exports/index"', response.body
    assert_match "\"id\":#{run.id}", response.body
    assert_match '"boxes_count":1', response.body
    assert_match '"exported":false', response.body
  end

  test "index paginates packing runs" do
    Stock.where(product: products(:one)).update_all(quantity: 1000)
    get slip_exports_path
    before = response.body[/"total_count":(\d+)/, 1].to_i

    21.times { |i| packed_run(number: format("ORD-SE-P%02d", i + 1)) }

    get slip_exports_path
    assert_equal before + 21, response.body[/"total_count":(\d+)/, 1].to_i
    assert_equal 20, response.body.scan(/"boxes_count":/).size

    get slip_exports_path, params: { page: 2 }
    assert_response :success
    assert_equal before + 1, response.body.scan(/"boxes_count":/).size
  end

  test "index shows exported_at for exported runs" do
    run = packed_run(number: "ORD-SE-201")
    run.update!(exported_at: Time.current)

    get slip_exports_path
    assert_response :success
    assert_match '"exported":true', response.body
    assert_match(/"exported_at":"\d{4}-\d{2}-\d{2}T/, response.body)
  end

  test "bulk export with no unexported runs does not start a batch" do
    exported = packed_run(number: "ORD-SE-202")
    exported.update!(exported_at: Time.current)

    assert_no_difference "BatchRun.count" do
      post bulk_export_slip_exports_path, params: { packing_run_ids: [ exported.id ] }
    end
    assert_redirected_to slip_exports_path
    follow_redirect!
    assert_match "出力対象が選択されていません", response.body
  end

  test "individual export starts a slip_export batch and redirects to it" do
    run = packed_run

    assert_difference "BatchRun.where(kind: 'slip_export').count", 1 do
      post export_slip_export_path(run)
    end
    batch = BatchRun.where(kind: "slip_export").last
    assert_redirected_to batch_run_path(batch)
    assert_equal [ run.id ], batch.input["packing_run_ids"]
    assert_equal 1, batch.total_count
  end

  test "exporting an already exported run does not start a batch" do
    run = packed_run
    run.update!(exported_at: Time.current)

    assert_no_difference "BatchRun.count" do
      post export_slip_export_path(run)
    end
    assert_redirected_to slip_exports_path
  end

  test "bulk export starts one batch for the selected unexported runs only" do
    run_a = packed_run(number: "ORD-SE-101")
    run_b = packed_run(number: "ORD-SE-102")
    exported = packed_run(number: "ORD-SE-103")
    exported.update!(exported_at: Time.current)

    assert_difference "BatchRun.where(kind: 'slip_export').count", 1 do
      post bulk_export_slip_exports_path, params: { packing_run_ids: [ run_a.id, run_b.id, exported.id ] }
    end
    batch = BatchRun.where(kind: "slip_export").last
    assert_redirected_to batch_run_path(batch)
    assert_equal [ run_a.id, run_b.id ], batch.input["packing_run_ids"]
    assert_equal 2, batch.total_count
  end
end
