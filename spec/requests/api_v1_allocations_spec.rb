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
    expect(response_json["errors"]).to eq([ "認証に失敗しました" ])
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
    expect(response_json["errors"]).to eq([ "認証に失敗しました" ])
    expect(order.reload.allocated?).to be_truthy
    expect(order.allocations.count).to eq(1)
    expect(stocks(:a_001).reload.allocated_quantity).to eq(3)
  end

  # ---- 引当 ----

  context "allocating a pending order" do
    before do
      @order = orders(:ord_001) # SKU-001 ×3、メイン倉庫に 10 + 20 個
      allocate_via_api(@order.order_number)
    end

    it "returns 201 with the allocated status and no slip number" do
      expect(response).to have_http_status(:created)
      body = response_json
      expect(body["order_number"]).to eq(@order.order_number)
      expect(body["status"]).to eq("allocated")
      expect(body["warehouse_code"]).to eq("MAIN")
      expect(body.key?("slip_number")).to be_falsey
    end

    it "returns the allocation split result" do
      expect(response_json["allocations"]).to eq(
        [ { "product_code" => "SKU-001", "quantity" => 3,
            "location_code" => "A001", "shelf_code" => "001" } ]
      )
    end

    it "marks the order allocated and reserves the stock" do
      expect(@order.reload.allocated?).to be_truthy
      expect(@order.warehouse).to eq(warehouses(:main))
      expect(stocks(:a_001).reload.allocated_quantity).to eq(3)
    end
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
    expect(response_json["errors"]).to eq([ "warehouse_code: 倉庫コードを指定してください" ])
    expect(order.reload.pending?).to be_truthy
  end

  it "allocate with unknown warehouse code is unprocessable" do
    allocate_via_api(orders(:ord_001).order_number, warehouse_code: "NO-SUCH")
    expect(response).to have_http_status(:unprocessable_entity)
    expect(response_json["errors"]).to eq([ "warehouse_code: 倉庫コード「NO-SUCH」が存在しません" ])
    expect(orders(:ord_001).reload.pending?).to be_truthy
  end

  it "allocate with insufficient stock is unprocessable and leaves no partial allocation" do
    order = create_order_with_line(order_number: "API-2026-201",
                                   product: products(:one), quantity: 31) # メイン倉庫は合計30個

    expect {
      allocate_via_api(order.order_number)
    }.not_to change { Allocation.count }
    expect(response).to have_http_status(:unprocessable_entity)

    expect(response_json["errors"]).to eq(
      [ "lines: 商品コード「SKU-001」の在庫が不足しています（必要数: 31、引当可能数: 30）" ]
    )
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
    expect(response_json["errors"]).to eq([ "注文 ORD-2026-001 は既に引当済みです" ])
  end

  it "allocate a packed order is conflict" do
    order = create_order_with_line(order_number: "API-2026-203",
                                   product: products(:one), quantity: 2)
    Orders::OrderAllocator::Allocate.new(order, warehouse: warehouses(:main)).call
    Shipping::BoxPacker.new(order.reload).call
    expect(order.reload.packed?).to be_truthy

    allocate_via_api(order.order_number)
    expect(response).to have_http_status(:conflict)
    expect(response_json["errors"]).to eq([ "箱割り済みの注文は引当できません" ])
    expect(order.reload.packed?).to be_truthy
  end

  it "allocate a shipped order is conflict" do
    allocate_via_api(orders(:ord_002).order_number)
    expect(response).to have_http_status(:conflict)
    expect(response_json["errors"]).to eq([ "出荷済みの注文は引当できません" ])
  end

  it "allocate a cancelled order is conflict" do
    allocate_via_api(orders(:ord_003).order_number)
    expect(response).to have_http_status(:conflict)
    expect(response_json["errors"]).to eq([ "キャンセル済みの注文は引当できません" ])
  end

  { "partially_returned" => "API-2026-210", "fully_returned" => "API-2026-211" }.each do |status, number|
    it "allocate a #{status} order is conflict" do
      order = create_order_with_line(order_number: number,
                                     product: products(:one), quantity: 1)
      order.update!(status: status)

      expect {
        allocate_via_api(order.order_number)
      }.not_to change { Allocation.count }
      expect(response).to have_http_status(:conflict)
      expect(response_json["errors"]).to eq([ "返品済みの注文は引当できません" ])
      expect(order.reload.status).to eq(status)
    end
  end

  it "allocate and release a partially_shipped order are conflict" do
    order = create_order_with_line(order_number: "API-2026-212",
                                   product: products(:one), quantity: 1)
    order.update!(status: "partially_shipped")

    allocate_via_api(order.order_number)
    expect(response).to have_http_status(:conflict)
    expect(response_json["errors"]).to eq([ "箱割り済みの注文は引当できません" ])

    delete api_v1_order_allocations_path(order.order_number),
           headers: auth_headers, as: :json
    expect(response).to have_http_status(:conflict)
    expect(response_json["errors"]).to eq([ "一部出荷済みの注文の引当は取り消せません" ])
    expect(order.reload.status).to eq("partially_shipped")
  end

  it "allocate unknown order is not found" do
    allocate_via_api("ORD-9999-999")
    expect(response).to have_http_status(:not_found)
    expect(response_json["errors"]).to eq([ "注文番号 ORD-9999-999 の注文が見つかりません" ])
  end

  # ---- 引当取消 ----

  context "releasing an allocated order" do
    before do
      @order = orders(:ord_001)
      allocate_via_api(@order.order_number)
      expect(response).to have_http_status(:created)
      expect(stocks(:a_001).reload.allocated_quantity).to eq(3)

      delete api_v1_order_allocations_path(@order.order_number),
             headers: auth_headers, as: :json
    end

    it "returns 200 with the pending status and no allocations" do
      expect(response).to have_http_status(:success)
      body = response_json
      expect(body["status"]).to eq("pending")
      expect(body["warehouse_code"]).to be_nil
      expect(body["allocations"]).to eq([])
    end

    it "restores the order to pending and frees the stock" do
      expect(@order.reload.pending?).to be_truthy
      expect(@order.warehouse).to be_nil
      expect(@order.allocations.count).to eq(0)
      expect(stocks(:a_001).reload.allocated_quantity).to eq(0)
    end
  end

  it "release a pending order is conflict" do
    order = orders(:ord_001)
    delete api_v1_order_allocations_path(order.order_number), headers: auth_headers, as: :json
    expect(response).to have_http_status(:conflict)
    expect(response_json["errors"]).to eq([ "注文 ORD-2026-001 は引当されていません" ])
  end

  it "release a packed order is conflict" do
    order = create_order_with_line(order_number: "API-2026-202",
                                   product: products(:one), quantity: 2)
    Orders::OrderAllocator::Allocate.new(order, warehouse: warehouses(:main)).call
    Shipping::BoxPacker.new(order.reload).call
    expect(order.reload.packed?).to be_truthy

    delete api_v1_order_allocations_path(order.order_number), headers: auth_headers, as: :json
    expect(response).to have_http_status(:conflict)
    expect(response_json["errors"]).to eq(
      [ "箱割り済みの注文の引当は取り消せません。先に箱割りを取り消してください" ]
    )
    expect(order.reload.packed?).to be_truthy
    expect(stocks(:a_001).reload.allocated_quantity).to eq(2)
  end

  it "release a shipped order is conflict" do
    delete api_v1_order_allocations_path(orders(:ord_002).order_number), headers: auth_headers, as: :json
    expect(response).to have_http_status(:conflict)
    expect(response_json["errors"]).to eq([ "出荷済みの注文の引当は取り消せません" ])
    expect(orders(:ord_002).reload.shipped?).to be_truthy
  end

  it "release a cancelled order is conflict" do
    delete api_v1_order_allocations_path(orders(:ord_003).order_number), headers: auth_headers, as: :json
    expect(response).to have_http_status(:conflict)
    expect(response_json["errors"]).to eq([ "キャンセル済みの注文の引当は取り消せません" ])
    expect(orders(:ord_003).reload.cancelled?).to be_truthy
  end

  { "partially_returned" => "API-2026-212", "fully_returned" => "API-2026-213" }.each do |status, number|
    it "release a #{status} order is conflict" do
      order = create_order_with_line(order_number: number,
                                     product: products(:one), quantity: 1)
      order.update!(status: status)

      delete api_v1_order_allocations_path(order.order_number), headers: auth_headers, as: :json
      expect(response).to have_http_status(:conflict)
      expect(response_json["errors"]).to eq([ "返品済みの注文の引当は取り消せません" ])
      expect(order.reload.status).to eq(status)
    end
  end

  it "release unknown order is not found" do
    delete api_v1_order_allocations_path("ORD-9999-999"), headers: auth_headers, as: :json
    expect(response).to have_http_status(:not_found)
    expect(response_json["errors"]).to eq([ "注文番号 ORD-9999-999 の注文が見つかりません" ])
  end
end
