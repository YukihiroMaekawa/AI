# frozen_string_literal: true

require "rails_helper"

# 外部連携用の在庫引当API（/api/v1/orders/:order_number/allocations）のリクエストスペック。
# 仕様は docs/specs/warehouse-system/api-orders.md を参照。
RSpec.describe "Api::V1 allocations" do
  include ApiKeyAuth

  def allocate_via_api(order_number, warehouse_code: "MAIN")
    post api_v1_order_allocations_path(order_number),
         params: { warehouse_code: warehouse_code }, headers: auth_headers, as: :json
  end

  # ---- 認証 ----

  it "allocate without api key is unauthorized" do
    post api_v1_order_allocations_path(orders(:ord_001).order_number),
         params: { warehouse_code: "MAIN" }, as: :json
    expect(response).to have_http_status(:unauthorized)
    expect(orders(:ord_001).reload.pending?).to be_truthy
  end

  it "release without api key is unauthorized" do
    # 取消可能な状態（引当済み）まで進めてから、キーなしで取消を試みる。
    # 未引当の注文だと「認証で弾かれた」のか「状態ガードで弾かれた」のか
    # 区別がつかないため、状態が変わっていないことまで確認する。
    order = orders(:ord_001)
    allocate_via_api(order.order_number)
    expect(response).to have_http_status(:created)

    delete api_v1_order_allocations_path(order.order_number), as: :json
    expect(response).to have_http_status(:unauthorized)
    expect(order.reload.allocated?).to be_truthy
    expect(order.allocations.count).to eq(1)
    expect(stocks(:a_001).reload.allocated_quantity).to eq(3)
  end

  # ---- 引当 ----

  it "allocate returns 201 with split result and no slip number" do
    order = orders(:ord_001) # SKU-001 ×3、メイン倉庫に 10 + 20 個
    stock = stocks(:a_001)

    allocate_via_api(order.order_number)
    expect(response).to have_http_status(:created)

    body = response_json
    expect(body["order_number"]).to eq(order.order_number)
    expect(body["status"]).to eq("allocated")
    expect(body["warehouse_code"]).to eq("MAIN")
    expect(body.key?("slip_number")).to be_falsey
    expect(body["allocations"]).to eq([ { "product_code" => "SKU-001", "quantity" => 3,
                                          "location_code" => "A001", "shelf_code" => "001" } ])

    expect(order.reload.allocated?).to be_truthy
    expect(order.warehouse).to eq(warehouses(:main))
    expect(stock.reload.allocated_quantity).to eq(3)
  end

  it "allocate splits across shelves in location and shelf code order" do
    order = create_order_with_line(order_number: "API-2026-200",
                                   product: products(:one), quantity: 15)

    allocate_via_api(order.order_number)
    expect(response).to have_http_status(:created)
    expect(response_json["allocations"]).to eq([
      { "product_code" => "SKU-001", "quantity" => 10,
        "location_code" => "A001", "shelf_code" => "001" },
      { "product_code" => "SKU-001", "quantity" => 5,
        "location_code" => "A001", "shelf_code" => "002" }
    ])
  end

  it "allocate without warehouse code is unprocessable" do
    order = orders(:ord_001)
    post api_v1_order_allocations_path(order.order_number),
         params: {}, headers: auth_headers, as: :json
    expect(response).to have_http_status(:unprocessable_entity)
    expect(response_json["errors"].any? { |e| e.include?("warehouse_code") }).to be_truthy
    expect(order.reload.pending?).to be_truthy
  end

  it "allocate with unknown warehouse code is unprocessable" do
    allocate_via_api(orders(:ord_001).order_number, warehouse_code: "NO-SUCH")
    expect(response).to have_http_status(:unprocessable_entity)
    expect(response_json["errors"].any? { |e| e.include?("warehouse_code") && e.include?("NO-SUCH") }).to be_truthy
    expect(orders(:ord_001).reload.pending?).to be_truthy
  end

  it "allocate with insufficient stock is unprocessable and leaves no partial allocation" do
    order = create_order_with_line(order_number: "API-2026-201",
                                   product: products(:one), quantity: 31) # メイン倉庫は合計30個

    expect {
      allocate_via_api(order.order_number)
    }.not_to change { Allocation.count }
    expect(response).to have_http_status(:unprocessable_entity)

    errors = response_json["errors"]
    expect(errors.any? { |e| e.include?("SKU-001") && e.include?("31") && e.include?("30") }).to be_truthy,
           "不足明細（商品コード・必要数・引当可能数）が返ること: #{errors}"
    expect(order.reload.pending?).to be_truthy
    expect(stocks(:a_001).reload.allocated_quantity).to eq(0)
    expect(stocks(:a_002).reload.allocated_quantity).to eq(0)
  end

  it "allocate an already allocated order is conflict" do
    order = orders(:ord_001)
    allocate_via_api(order.order_number)
    expect(response).to have_http_status(:created)

    allocate_via_api(order.order_number)
    expect(response).to have_http_status(:conflict)
    expect(response_json["errors"].any? { |e| e.include?("引当済み") }).to be_truthy
  end

  it "allocate a packed order is conflict" do
    order = create_order_with_line(order_number: "API-2026-203",
                                   product: products(:one), quantity: 2)
    OrderAllocator.new(order, warehouse: warehouses(:main)).allocate!
    BoxPacker.new(order.reload).pack!
    expect(order.reload.packed?).to be_truthy

    allocate_via_api(order.order_number)
    expect(response).to have_http_status(:conflict)
    expect(response_json["errors"].any? { |e| e.include?("箱割り済みの注文は引当できません") }).to be_truthy
    expect(order.reload.packed?).to be_truthy
  end

  it "allocate a shipped order is conflict" do
    allocate_via_api(orders(:ord_002).order_number)
    expect(response).to have_http_status(:conflict)
    expect(response_json["errors"].any? { |e| e.include?("出荷済みの注文は引当できません") }).to be_truthy
  end

  it "allocate a cancelled order is conflict" do
    allocate_via_api(orders(:ord_003).order_number)
    expect(response).to have_http_status(:conflict)
    expect(response_json["errors"].any? { |e| e.include?("キャンセル済みの注文は引当できません") }).to be_truthy
  end

  it "allocate unknown order is not found" do
    allocate_via_api("ORD-9999-999")
    expect(response).to have_http_status(:not_found)
    expect(response_json["errors"]).to be_present
  end

  # ---- 引当取消 ----

  it "release returns 200 and restores the order to pending" do
    order = orders(:ord_001)
    allocate_via_api(order.order_number)
    expect(response).to have_http_status(:created)
    expect(stocks(:a_001).reload.allocated_quantity).to eq(3)

    delete api_v1_order_allocations_path(order.order_number), headers: auth_headers, as: :json
    expect(response).to have_http_status(:success)

    body = response_json
    expect(body["status"]).to eq("pending")
    expect(body["warehouse_code"]).to be_nil
    expect(body["allocations"]).to eq([])

    expect(order.reload.pending?).to be_truthy
    expect(order.warehouse).to be_nil
    expect(order.allocations.count).to eq(0)
    expect(stocks(:a_001).reload.allocated_quantity).to eq(0)
  end

  it "release a pending order is conflict" do
    order = orders(:ord_001)
    delete api_v1_order_allocations_path(order.order_number), headers: auth_headers, as: :json
    expect(response).to have_http_status(:conflict)
    expect(response_json["errors"].any? { |e| e.include?("引当されていません") }).to be_truthy
  end

  it "release a packed order is conflict" do
    order = create_order_with_line(order_number: "API-2026-202",
                                   product: products(:one), quantity: 2)
    OrderAllocator.new(order, warehouse: warehouses(:main)).allocate!
    BoxPacker.new(order.reload).pack!
    expect(order.reload.packed?).to be_truthy

    delete api_v1_order_allocations_path(order.order_number), headers: auth_headers, as: :json
    expect(response).to have_http_status(:conflict)
    expect(order.reload.packed?).to be_truthy
    expect(stocks(:a_001).reload.allocated_quantity).to eq(2)
  end

  it "release a shipped order is conflict" do
    delete api_v1_order_allocations_path(orders(:ord_002).order_number), headers: auth_headers, as: :json
    expect(response).to have_http_status(:conflict)
    expect(response_json["errors"].any? { |e| e.include?("出荷済みの注文の引当は取り消せません") }).to be_truthy
    expect(orders(:ord_002).reload.shipped?).to be_truthy
  end

  it "release a cancelled order is conflict" do
    delete api_v1_order_allocations_path(orders(:ord_003).order_number), headers: auth_headers, as: :json
    expect(response).to have_http_status(:conflict)
    expect(response_json["errors"].any? { |e| e.include?("キャンセル済みの注文の引当は取り消せません") }).to be_truthy
    expect(orders(:ord_003).reload.cancelled?).to be_truthy
  end

  it "release unknown order is not found" do
    delete api_v1_order_allocations_path("ORD-9999-999"), headers: auth_headers, as: :json
    expect(response).to have_http_status(:not_found)
    expect(response_json["errors"]).to be_present
  end
end
