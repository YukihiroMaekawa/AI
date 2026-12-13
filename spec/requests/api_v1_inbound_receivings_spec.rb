# frozen_string_literal: true

require "rails_helper"

# 外部連携用の入庫確定・入庫取消API
# （/api/v1/inbound_schedules/:schedule_number/receiving）のリクエストスペック。
# 仕様は docs/specs/warehouse-system/api-inbound.md を参照。
RSpec.describe "Api::V1 inbound receivings" do
  include ApiKeyAuth

  def receive_via_api(schedule_number, lines)
    post api_v1_inbound_schedule_receiving_path(schedule_number),
         params: { lines: lines }, headers: auth_headers, as: :json
  end

  def full_assignments
    [ { product_code: "SKU-001", location_code: "A001", shelf_code: "001" },
      { product_code: "SKU-002", location_code: "A002", shelf_code: "001" } ]
  end

  # ---- 認証 ----

  it "receive without api key is unauthorized" do
    post api_v1_inbound_schedule_receiving_path("INB-2026-001"),
         params: { lines: full_assignments }, as: :json
    expect(response).to have_http_status(:unauthorized)
    expect(inbound_schedules(:inb_001).reload.pending?).to be_truthy
  end

  # ---- 入庫確定 ----

  context "receiving a schedule with full assignments" do
    before { receive_via_api("INB-2026-001", full_assignments) }

    it "returns 201 with the received status and recorded shelves" do
      expect(response).to have_http_status(:created)
      body = response_json
      expect(body["status"]).to eq("received")
      lines = body["lines"].index_by { |l| l["product_code"] }
      expect(lines["SKU-001"]["location_code"]).to eq("A001")
      expect(lines["SKU-001"]["shelf_code"]).to eq("001")
      expect(lines["SKU-001"]["received_at"]).to be_present
      expect(lines["SKU-002"]["location_code"]).to eq("A002")
      expect(lines["SKU-002"]["shelf_code"]).to eq("001")
    end

    it "adds the received quantities to the shelf stocks" do
      # 棚在庫へ加算される（既存レコードへの加算）
      expect(stocks(:a_001).reload.quantity).to eq(20) # 10 + 10
      expect(stocks(:b_001).reload.quantity).to eq(10) # 5 + 5
      expect(inbound_schedules(:inb_001).reload.received?).to be_truthy
    end
  end

  it "receive with expiry dates creates lots and returns the expiry date per line" do
    assignments = [
      { product_code: "SKU-001", location_code: "A001", shelf_code: "001", expiry_date: "2027-03-31" },
      { product_code: "SKU-002", location_code: "A002", shelf_code: "001" }
    ]
    receive_via_api("INB-2026-001", assignments)
    expect(response).to have_http_status(:created)

    lines = response_json["lines"].index_by { |l| l["product_code"] }
    expect(lines["SKU-001"]["expiry_date"]).to eq("2027-03-31")
    expect(lines["SKU-002"]["expiry_date"]).to be_nil

    lot = Stock.find_by!(product: products(:one), shelf: shelves(:a001_001),
                         expiry_date: Date.new(2027, 3, 31))
    expect(lot.quantity).to eq(10)
    expect(stocks(:a_001).reload.quantity).to eq(10)
  end

  it "receive with an invalid expiry date is unprocessable and changes nothing" do
    assignments = [
      { product_code: "SKU-001", location_code: "A001", shelf_code: "001", expiry_date: "2027-13-40" },
      { product_code: "SKU-002", location_code: "A002", shelf_code: "001" }
    ]
    receive_via_api("INB-2026-001", assignments)
    expect(response).to have_http_status(:unprocessable_entity)
    expect(response_json["errors"]).to eq([ "lines[0].expiry_date: 賞味期限「2027-13-40」の日付形式が不正です" ])
    expect(inbound_schedules(:inb_001).reload.pending?).to be_truthy
  end

  it "receive with a missing line assignment is unprocessable and changes nothing" do
    receive_via_api("INB-2026-001", full_assignments.first(1))
    expect(response).to have_http_status(:unprocessable_entity)
    expect(response_json["errors"]).to eq([ "lines: 商品コード「SKU-002」の入庫先の棚が指定されていません" ])
    expect(inbound_schedules(:inb_001).reload.pending?).to be_truthy
    expect(stocks(:a_001).reload.quantity).to eq(10)
  end

  it "receive with an unknown shelf is unprocessable" do
    receive_via_api("INB-2026-001",
                    [ { product_code: "SKU-001", location_code: "A001", shelf_code: "999" },
                      { product_code: "SKU-002", location_code: "A002", shelf_code: "001" } ])
    expect(response).to have_http_status(:unprocessable_entity)
    expect(response_json["errors"]).to eq([ "lines[0].shelf_code: 棚（ロケーションコード「A001」・棚コード「999」）が入庫予定の倉庫に存在しません" ])
    expect(inbound_schedules(:inb_001).reload.pending?).to be_truthy
  end

  it "receive with a shelf in another warehouse is unprocessable" do
    location = Location.create!(warehouse: warehouses(:sub), code: "B001", name: "サブ倉庫")
    Shelf.create!(location: location, code: "001", name: "サブ棚")

    receive_via_api("INB-2026-001",
                    [ { product_code: "SKU-001", location_code: "B001", shelf_code: "001" },
                      { product_code: "SKU-002", location_code: "A002", shelf_code: "001" } ])
    expect(response).to have_http_status(:unprocessable_entity)
    expect(response_json["errors"]).to eq([ "lines[0].shelf_code: 棚（ロケーションコード「B001」・棚コード「001」）が入庫予定の倉庫に存在しません" ])
    expect(inbound_schedules(:inb_001).reload.pending?).to be_truthy
    expect(stocks(:a_001).reload.quantity).to eq(10)
  end

  it "receive with a product not in the schedule is unprocessable" do
    receive_via_api("INB-2026-001",
                    full_assignments + [ { product_code: "SKU-999", location_code: "A001",
                                           shelf_code: "001" } ])
    expect(response).to have_http_status(:unprocessable_entity)
    expect(response_json["errors"]).to eq([ "lines[2].product_code: 入庫予定明細にない商品コード「SKU-999」です" ])
    expect(inbound_schedules(:inb_001).reload.pending?).to be_truthy
  end

  it "receive an already received schedule is conflict" do
    receive_via_api("INB-2026-002", [ { product_code: "SKU-001", location_code: "A001", shelf_code: "001" } ])
    expect(response).to have_http_status(:conflict)
    expect(response_json["errors"]).to eq([ "入庫予定 INB-2026-002 は既に入庫済みです" ])
  end

  it "receive an unknown schedule is not found" do
    receive_via_api("NOPE", full_assignments)
    expect(response).to have_http_status(:not_found)
    expect(response_json["errors"]).to eq([ "入庫予定番号 NOPE の入庫予定が見つかりません" ])
  end

  # ---- 入庫取消 ----

  it "cancel returns 200, subtracts stocks and clears line records" do
    delete api_v1_inbound_schedule_receiving_path("INB-2026-002"),
           headers: auth_headers, as: :json
    expect(response).to have_http_status(:success)

    body = response_json
    expect(body["status"]).to eq("pending")
    line = body["lines"].first
    expect(line["location_code"]).to be_nil
    expect(line["shelf_code"]).to be_nil
    expect(line["received_at"]).to be_nil

    expect(stocks(:a_001).reload.quantity).to eq(3) # 10 - 7
    expect(inbound_schedules(:inb_002).reload.pending?).to be_truthy
  end

  it "cancel is blocked with reasons when received stock is already allocated" do
    receive_via_api("INB-2026-001", full_assignments)
    expect(response).to have_http_status(:created)
    # SKU-001 の棚在庫 20 のうち 15 を引当済みにし、空きを入庫分 10 未満にする
    stocks(:a_001).update!(allocated_quantity: 15)

    delete api_v1_inbound_schedule_receiving_path("INB-2026-001"),
           headers: auth_headers, as: :json
    expect(response).to have_http_status(:unprocessable_entity)
    expect(response_json["errors"]).to eq([ "SKU-001 商品A（A001 第1倉庫 / 棚001）: 在庫数20 − 引当済み数15 = 5 のため、入庫分10を取り消せません" ])
    # 何も差し引かれず、入庫済みのまま
    expect(inbound_schedules(:inb_001).reload.received?).to be_truthy
    expect(stocks(:a_001).reload.quantity).to eq(20)
    expect(stocks(:b_001).reload.quantity).to eq(10)
  end

  it "cancel a pending schedule is conflict" do
    delete api_v1_inbound_schedule_receiving_path("INB-2026-001"),
           headers: auth_headers, as: :json
    expect(response).to have_http_status(:conflict)
    expect(response_json["errors"]).to eq([ "入庫予定 INB-2026-001 は入庫済みではありません" ])
  end

  it "cancel an unknown schedule is not found" do
    delete api_v1_inbound_schedule_receiving_path("NOPE"),
           headers: auth_headers, as: :json
    expect(response).to have_http_status(:not_found)
    expect(response_json["errors"]).to eq([ "入庫予定番号 NOPE の入庫予定が見つかりません" ])
  end
end
