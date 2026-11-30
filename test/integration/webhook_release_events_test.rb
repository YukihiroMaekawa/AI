# frozen_string_literal: true

require "test_helper"

# Webhook の「取消系イベント」と「バッチ経由の引当」の発火テスト。
# allocation.created（画面の個別引当）や業務イベントのサービス経由の発火は
# 既存テストで担保されているが、allocation.released / packing.released は
# 発火を検証するテストが無く、バッチ経由の引当も経路が未確認だった。
# 改修で発火呼び出しが落ちても検出できるよう、実際の入口から検証する。
class WebhookReleaseEventsIntegrationTest < ActionDispatch::IntegrationTest
  API_KEY = "test-api-key"

  setup do
    @original_keys = ENV["ORDER_API_KEYS"]
    ENV["ORDER_API_KEYS"] = API_KEY
  end

  teardown do
    if @original_keys.nil?
      ENV.delete("ORDER_API_KEYS")
    else
      ENV["ORDER_API_KEYS"] = @original_keys
    end
  end

  def create_webhook(events)
    Webhook.create!(name: "テスト連携先", url: "https://example.com/hook", events: events)
  end

  def deliveries(event)
    WebhookDelivery.where(event: event)
  end

  def allocated_order(number, quantity: 5)
    order = create_order_with_line(
      order_number: number, product: products(:one), quantity: quantity
    )
    OrderAllocator.new(order, warehouse: warehouses(:main)).allocate!
    order.reload
  end

  test "releasing an allocation from the screen fires allocation.released" do
    create_webhook(%w[allocation.released])
    order = allocated_order("ORD-WHR-001")

    assert_difference "deliveries('allocation.released').count", 1 do
      post release_allocation_path(order)
    end
    assert_redirected_to allocations_path
    assert_equal "pending", order.reload.status
    delivery = deliveries("allocation.released").last
    assert_equal "ORD-WHR-001", delivery.payload.dig("data", "order_number")
  end

  test "releasing an allocation via the API fires allocation.released" do
    create_webhook(%w[allocation.released])
    order = allocated_order("ORD-WHR-002")

    assert_difference "deliveries('allocation.released').count", 1 do
      delete api_v1_order_allocations_path(order.order_number),
             headers: { "Authorization" => "Bearer #{API_KEY}" }, as: :json
    end
    assert_response :success
    assert_equal "pending", order.reload.status
    delivery = deliveries("allocation.released").last
    assert_equal "ORD-WHR-002", delivery.payload.dig("data", "order_number")
  end

  test "unpacking from the screen fires packing.released" do
    create_webhook(%w[packing.released])
    order = allocated_order("ORD-WHR-003")
    BoxPacker.new(order).pack!

    assert_difference "deliveries('packing.released').count", 1 do
      post unpack_packing_path(order)
    end
    assert_redirected_to packings_path
    assert_equal "allocated", order.reload.status
    delivery = deliveries("packing.released").last
    assert_equal "ORD-WHR-003", delivery.payload.dig("data", "order_number")
  end

  test "bulk allocation batch fires allocation.created for each allocated order" do
    create_webhook(%w[allocation.created])
    first = create_order_with_line(
      order_number: "ORD-WHR-004", product: products(:one), quantity: 3
    )
    second = create_order_with_line(
      order_number: "ORD-WHR-005", product: products(:one), quantity: 4
    )
    batch = BatchRun.create!(
      kind: "bulk_allocation", total_count: 2,
      input: { order_ids: [ first.id, second.id ], warehouse_id: warehouses(:main).id }
    )

    assert_difference "deliveries('allocation.created').count", 2 do
      BulkAllocationJob.perform_now(batch.id)
    end
    assert_equal "completed", batch.reload.status
    numbers = deliveries("allocation.created").map { |d| d.payload.dig("data", "order_number") }
    assert_includes numbers, "ORD-WHR-004"
    assert_includes numbers, "ORD-WHR-005"
  end
end
