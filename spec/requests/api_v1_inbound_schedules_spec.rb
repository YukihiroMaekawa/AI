# frozen_string_literal: true

require "rails_helper"

# 外部連携用の入庫予定API（/api/v1/inbound_schedules）のリクエストスペック。
# 仕様は docs/specs/warehouse-system/api-inbound.md を参照。
RSpec.describe "Api::V1 inbound schedules" do
  include ApiKeyAuth

  NEW_SCHEDULE_NUMBER = "API-INB-001"

  def valid_payload(overrides = {})
    {
      schedule_number: NEW_SCHEDULE_NUMBER,
      supplier_code: "SUP-001",
      warehouse_code: "MAIN",
      scheduled_date: "2026-12-25",
      lines: [ { product_code: "SKU-001", quantity: 2 } ]
    }.merge(overrides)
  end

  # ---- 認証 ----

  it "request without api key is unauthorized" do
    get api_v1_inbound_schedule_path("INB-2026-001"), as: :json
    expect(response).to have_http_status(:unauthorized)
    expect(response_json["errors"]).to eq([ "認証に失敗しました" ])
  end

  # ---- 登録 ----

  it "create schedule returns 201 and merges duplicate product lines" do
    expect {
      post api_v1_inbound_schedules_path,
           params: valid_payload(lines: [ { product_code: "SKU-001", quantity: 2 },
                                          { product_code: "SKU-001", quantity: 3 },
                                          { product_code: "SKU-002", quantity: 4 } ]),
           headers: auth_headers, as: :json
    }.to change { InboundSchedule.count }.by(1)
    expect(response).to have_http_status(:created)

    body = response_json
    expect(body["schedule_number"]).to eq(NEW_SCHEDULE_NUMBER)
    expect(body["status"]).to eq("pending")
    expect(body["supplier_code"]).to eq("SUP-001")
    expect(body["supplier_name"]).to eq("仕入先A")
    expect(body["warehouse_code"]).to eq("MAIN")
    expect(body["scheduled_date"]).to eq("2026-12-25")
    expect(body["lines"]).to eq(
      [ { "product_code" => "SKU-001", "product_name" => "商品A", "quantity" => 5,
          "location_code" => nil, "shelf_code" => nil, "expiry_date" => nil, "received_at" => nil },
        { "product_code" => "SKU-002", "product_name" => "商品B", "quantity" => 4,
          "location_code" => nil, "shelf_code" => nil, "expiry_date" => nil, "received_at" => nil } ]
    )
  end

  it "create with unknown supplier code is unprocessable" do
    expect {
      post api_v1_inbound_schedules_path,
           params: valid_payload(supplier_code: "NO-SUCH"),
           headers: auth_headers, as: :json
    }.not_to change { InboundSchedule.count }
    expect(response).to have_http_status(:unprocessable_entity)
    expect(response_json["errors"]).to eq([ "supplier_code: 仕入先コード「NO-SUCH」が存在しません" ])
  end

  it "create without supplier code is unprocessable" do
    expect {
      post api_v1_inbound_schedules_path,
           params: valid_payload.except(:supplier_code),
           headers: auth_headers, as: :json
    }.not_to change { InboundSchedule.count }
    expect(response).to have_http_status(:unprocessable_entity)
    expect(response_json["errors"]).to eq([ "supplier_code: 仕入先コードを指定してください" ])
  end

  it "create with unknown warehouse code is unprocessable" do
    expect {
      post api_v1_inbound_schedules_path,
           params: valid_payload(warehouse_code: "NO-SUCH"),
           headers: auth_headers, as: :json
    }.not_to change { InboundSchedule.count }
    expect(response).to have_http_status(:unprocessable_entity)
    expect(response_json["errors"]).to eq([ "warehouse_code: 倉庫コード「NO-SUCH」が存在しません" ])
  end

  it "create with unknown product code is unprocessable with line position" do
    expect {
      post api_v1_inbound_schedules_path,
           params: valid_payload(lines: [ { product_code: "SKU-001", quantity: 1 },
                                          { product_code: "NO-SUCH", quantity: 1 } ]),
           headers: auth_headers, as: :json
    }.not_to change { InboundSchedule.count }
    expect(response).to have_http_status(:unprocessable_entity)
    expect(response_json["errors"]).to eq([ "lines[1].product_code: 商品コード「NO-SUCH」が存在しません" ])
  end

  it "create with duplicate schedule number is unprocessable" do
    expect {
      post api_v1_inbound_schedules_path,
           params: valid_payload(schedule_number: "INB-2026-001"),
           headers: auth_headers, as: :json
    }.not_to change { InboundSchedule.count }
    expect(response).to have_http_status(:unprocessable_entity)
    expect(response_json["errors"]).to eq([ "schedule_number: has already been taken" ])
  end

  it "create without lines is unprocessable" do
    expect {
      post api_v1_inbound_schedules_path,
           params: valid_payload(lines: []),
           headers: auth_headers, as: :json
    }.not_to change { InboundSchedule.count }
    expect(response).to have_http_status(:unprocessable_entity)
    expect(response_json["errors"]).to eq([ "inbound_schedule_lines: を1件以上入力してください" ])
  end

  # ---- 参照 ----

  it "show returns the pending schedule" do
    get api_v1_inbound_schedule_path("INB-2026-001"), headers: auth_headers, as: :json
    expect(response).to have_http_status(:success)

    body = response_json
    expect(body["schedule_number"]).to eq("INB-2026-001")
    expect(body["status"]).to eq("pending")
    expect(body["supplier_code"]).to eq("SUP-001")
    expect(body["warehouse_code"]).to eq("MAIN")
    expect(body["scheduled_date"]).to eq("2026-12-15")
    expect(body["lines"].map { |l| [ l["product_code"], l["quantity"] ] }.sort)
      .to eq([ [ "SKU-001", 10 ], [ "SKU-002", 5 ] ])
    expect(body["lines"].first["shelf_code"]).to be_nil
    expect(body["lines"].first["received_at"]).to be_nil
  end

  it "show returns the received schedule with shelf and received_at" do
    get api_v1_inbound_schedule_path("INB-2026-002"), headers: auth_headers, as: :json
    expect(response).to have_http_status(:success)

    body = response_json
    expect(body["status"]).to eq("received")
    line = body["lines"].first
    expect(line["product_code"]).to eq("SKU-001")
    expect(line["quantity"]).to eq(7)
    expect(line["location_code"]).to eq("A001")
    expect(line["shelf_code"]).to eq("001")
    expect(line["received_at"]).to be_present
  end

  it "show with unknown number is not found" do
    get api_v1_inbound_schedule_path("NOPE"), headers: auth_headers, as: :json
    expect(response).to have_http_status(:not_found)
    expect(response_json["errors"]).to eq([ "入庫予定番号 NOPE の入庫予定が見つかりません" ])
  end

  # ---- 更新 ----

  it "update changes header fields and ignores schedule_number" do
    patch api_v1_inbound_schedule_path("INB-2026-001"),
          params: { schedule_number: "CHANGED", supplier_code: "SUP-002",
                    scheduled_date: "2026-12-20" },
          headers: auth_headers, as: :json
    expect(response).to have_http_status(:success)

    body = response_json
    expect(body["schedule_number"]).to eq("INB-2026-001")
    expect(body["supplier_code"]).to eq("SUP-002")
    expect(body["scheduled_date"]).to eq("2026-12-20")
    # 明細は送っていないので維持される
    expect(body["lines"].map { |l| l["product_code"] }.sort).to eq(%w[SKU-001 SKU-002])
  end

  it "update replaces lines when lines are sent" do
    patch api_v1_inbound_schedule_path("INB-2026-001"),
          params: { lines: [ { product_code: "SKU-002", quantity: 9 } ] },
          headers: auth_headers, as: :json
    expect(response).to have_http_status(:success)
    expect(response_json["lines"].map { |l| [ l["product_code"], l["quantity"] ] })
      .to eq([ [ "SKU-002", 9 ] ])
    expect(inbound_schedules(:inb_001).inbound_schedule_lines.count).to eq(1)
  end

  it "update with unknown supplier code is unprocessable" do
    patch api_v1_inbound_schedule_path("INB-2026-001"),
          params: { supplier_code: "NO-SUCH" },
          headers: auth_headers, as: :json
    expect(response).to have_http_status(:unprocessable_entity)
    expect(response_json["errors"]).to eq([ "supplier_code: 仕入先コード「NO-SUCH」が存在しません" ])
    expect(inbound_schedules(:inb_001).reload.supplier).to eq(suppliers(:sup_one))
  end

  it "update with unknown product code in lines is unprocessable" do
    patch api_v1_inbound_schedule_path("INB-2026-001"),
          params: { lines: [ { product_code: "NO-SUCH", quantity: 1 } ] },
          headers: auth_headers, as: :json
    expect(response).to have_http_status(:unprocessable_entity)
    expect(response_json["errors"]).to eq([ "lines[0].product_code: 商品コード「NO-SUCH」が存在しません" ])
    expect(inbound_schedules(:inb_001).inbound_schedule_lines.count).to eq(2)
  end

  it "update changes warehouse by warehouse_code" do
    patch api_v1_inbound_schedule_path("INB-2026-001"),
          params: { warehouse_code: "SUB" },
          headers: auth_headers, as: :json
    expect(response).to have_http_status(:success)
    expect(response_json["warehouse_code"]).to eq("SUB")
    expect(inbound_schedules(:inb_001).reload.warehouse).to eq(warehouses(:sub))
  end

  it "update with unknown warehouse code is unprocessable" do
    patch api_v1_inbound_schedule_path("INB-2026-001"),
          params: { warehouse_code: "NO-SUCH" },
          headers: auth_headers, as: :json
    expect(response).to have_http_status(:unprocessable_entity)
    expect(response_json["errors"]).to eq([ "warehouse_code: 倉庫コード「NO-SUCH」が存在しません" ])
    expect(inbound_schedules(:inb_001).reload.warehouse).to eq(warehouses(:main))
  end

  it "update with blank scheduled_date is unprocessable" do
    patch api_v1_inbound_schedule_path("INB-2026-001"),
          params: { scheduled_date: "" },
          headers: auth_headers, as: :json
    expect(response).to have_http_status(:unprocessable_entity)
    expect(response_json["errors"]).to eq([ "scheduled_date: can't be blank" ])
    expect(inbound_schedules(:inb_001).reload.scheduled_date).to eq(Date.new(2026, 12, 15))
  end

  it "update with empty lines is unprocessable and keeps existing lines" do
    # 明細0件は OrderLinesResolver を通過し、update_with_lines の
    # モデル検証（must_have_lines）で RecordInvalid になる経路
    patch api_v1_inbound_schedule_path("INB-2026-001"),
          params: { lines: [] },
          headers: auth_headers, as: :json
    expect(response).to have_http_status(:unprocessable_entity)
    expect(response_json["errors"]).to eq([ "inbound_schedule_lines: を1件以上入力してください" ])
    expect(inbound_schedules(:inb_001).reload.inbound_schedule_lines.count).to eq(2)
  end

  it "update with zero quantity line is unprocessable and keeps existing lines" do
    # quantity 0 はモデル検証の前に OrderLinesResolver で弾かれる
    patch api_v1_inbound_schedule_path("INB-2026-001"),
          params: { lines: [ { product_code: "SKU-001", quantity: 0 } ] },
          headers: auth_headers, as: :json
    expect(response).to have_http_status(:unprocessable_entity)
    expect(response_json["errors"]).to eq([ "lines[0].quantity: は1以上の整数で入力してください" ])
    expect(inbound_schedules(:inb_001).reload.inbound_schedule_lines.count).to eq(2)
  end

  it "update received schedule is conflict" do
    patch api_v1_inbound_schedule_path("INB-2026-002"),
          params: { scheduled_date: "2026-12-31" },
          headers: auth_headers, as: :json
    expect(response).to have_http_status(:conflict)
    expect(response_json["errors"]).to eq([ "入庫済みの入庫予定は変更できません。先に入庫を取り消してください" ])
    expect(inbound_schedules(:inb_002).reload.scheduled_date).to eq(Date.new(2026, 12, 18))
  end

  it "update unknown schedule is not found" do
    patch api_v1_inbound_schedule_path("NOPE"),
          params: { scheduled_date: "2026-12-31" },
          headers: auth_headers, as: :json
    expect(response).to have_http_status(:not_found)
    expect(response_json["errors"]).to eq([ "入庫予定番号 NOPE の入庫予定が見つかりません" ])
  end

  # ---- 削除 ----

  it "delete pending schedule removes it physically" do
    expect {
      delete api_v1_inbound_schedule_path("INB-2026-001"), headers: auth_headers, as: :json
    }.to change { InboundSchedule.count }.by(-1)
    expect(response).to have_http_status(:success)
    expect(response_json["schedule_number"]).to eq("INB-2026-001")
    expect(response_json["status"]).to eq("pending")
  end

  it "delete received schedule is conflict" do
    expect {
      delete api_v1_inbound_schedule_path("INB-2026-002"), headers: auth_headers, as: :json
    }.not_to change { InboundSchedule.count }
    expect(response).to have_http_status(:conflict)
    expect(response_json["errors"]).to eq([ "入庫済みの入庫予定は削除できません" ])
  end

  it "delete unknown schedule is not found" do
    delete api_v1_inbound_schedule_path("NOPE"), headers: auth_headers, as: :json
    expect(response).to have_http_status(:not_found)
    expect(response_json["errors"]).to eq([ "入庫予定番号 NOPE の入庫予定が見つかりません" ])
  end
end
