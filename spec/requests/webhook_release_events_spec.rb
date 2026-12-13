# frozen_string_literal: true

require "rails_helper"

# Webhook の「取消系イベント」と「バッチ経由の引当」の発火テスト。
# allocation.created（画面の個別引当）や業務イベントのサービス経由の発火は
# 既存テストで担保されているが、allocation.released / packing.released は
# 発火を検証するテストが無く、バッチ経由の引当も経路が未確認だった。
# 改修で発火呼び出しが落ちても検出できるよう、実際の入口から検証する。
RSpec.describe "Webhook release events" do
  include ApiKeyAuth

  def deliveries(event)
    WebhookDelivery.where(event: event)
  end

  def allocated_order(number, quantity: 5)
    create_allocated_order(order_number: number, product: products(:one), quantity: quantity)
  end

  it "releasing an allocation from the screen fires allocation.released" do
    create_webhook(%w[allocation.released])
    order = allocated_order("ORD-WHR-001")

    expect {
      post release_allocation_path(order)
    }.to change { deliveries("allocation.released").count }.by(1)
    expect(response).to redirect_to(allocations_path)
    expect(order.reload.status).to eq("pending")
    delivery = deliveries("allocation.released").last
    expect(delivery.payload.dig("data", "order_number")).to eq("ORD-WHR-001")
  end

  it "releasing an allocation via the API fires allocation.released" do
    create_webhook(%w[allocation.released])
    order = allocated_order("ORD-WHR-002")

    expect {
      delete api_v1_order_allocations_path(order.order_number),
             headers: { "Authorization" => "Bearer #{ApiKeyAuth::API_KEY}" }, as: :json
    }.to change { deliveries("allocation.released").count }.by(1)
    expect(response).to have_http_status(:success)
    expect(order.reload.status).to eq("pending")
    delivery = deliveries("allocation.released").last
    expect(delivery.payload.dig("data", "order_number")).to eq("ORD-WHR-002")
  end

  it "unpacking from the screen fires packing.released" do
    create_webhook(%w[packing.released])
    order = allocated_order("ORD-WHR-003")
    Shipping::BoxPacker.new(order).call

    expect {
      post unpack_packing_path(order)
    }.to change { deliveries("packing.released").count }.by(1)
    expect(response).to redirect_to(packings_path)
    expect(order.reload.status).to eq("allocated")
    delivery = deliveries("packing.released").last
    expect(delivery.payload.dig("data", "order_number")).to eq("ORD-WHR-003")
  end

  it "bulk allocation batch fires allocation.created for each allocated order" do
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

    expect {
      BulkAllocationJob.perform_now(batch.id)
    }.to change { deliveries("allocation.created").count }.by(2)
    expect(batch.reload.status).to eq("completed")
    numbers = deliveries("allocation.created").map { |d| d.payload.dig("data", "order_number") }
    expect(numbers).to include("ORD-WHR-004")
    expect(numbers).to include("ORD-WHR-005")
  end
end
