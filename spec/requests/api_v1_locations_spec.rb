# frozen_string_literal: true

require "rails_helper"

# 外部連携用のロケーションマスターAPI
# （/api/v1/warehouses/:warehouse_code/locations）のリクエストスペック。
# 仕様は docs/specs/warehouse-system/api-masters.md を参照。
RSpec.describe "Api::V1 locations" do
  include ApiKeyAuth

  # ---- 認証 ----

  it "request without api key is unauthorized" do
    get api_v1_warehouse_locations_path("MAIN"), as: :json
    expect(response).to have_http_status(:unauthorized)
    expect(response_json["errors"]).to eq([ "認証に失敗しました" ])
  end

  # ---- 一覧 ----

  it "index returns locations of the warehouse with pagination" do
    get api_v1_warehouse_locations_path("MAIN"), headers: auth_headers, as: :json
    expect(response).to have_http_status(:success)

    body = response_json
    expect(body["locations"].map { |l| l["code"] }).to eq(%w[A001 A002])
    expect(body["locations"].first["warehouse_code"]).to eq("MAIN")
    expect(body["pagination"]).to eq({ "page" => 1, "total_pages" => 1, "total_count" => 2 })
  end

  it "index with unknown warehouse is not found" do
    get api_v1_warehouse_locations_path("NOPE"), headers: auth_headers, as: :json
    expect(response).to have_http_status(:not_found)
    expect(response_json["errors"]).to eq([ "倉庫コード NOPE の倉庫が見つかりません" ])
  end

  # ---- 登録 ----

  it "create location returns 201" do
    expect {
      post api_v1_warehouse_locations_path("MAIN"),
           params: { code: "B001", name: "第3倉庫" },
           headers: auth_headers, as: :json
    }.to change { Location.count }.by(1)
    expect(response).to have_http_status(:created)

    body = response_json
    expect(body["code"]).to eq("B001")
    expect(body["warehouse_code"]).to eq("MAIN")
    expect(Location.find_by!(code: "B001").warehouse).to eq(warehouses(:main))
  end

  it "create with duplicate code in same warehouse is unprocessable" do
    expect {
      post api_v1_warehouse_locations_path("MAIN"),
           params: { code: "A001", name: "重複ロケーション" },
           headers: auth_headers, as: :json
    }.not_to change { Location.count }
    expect(response).to have_http_status(:unprocessable_entity)
    expect(response_json["errors"]).to eq([ "code: has already been taken" ])
  end

  it "create with same code in another warehouse succeeds" do
    expect {
      post api_v1_warehouse_locations_path("SUB"),
           params: { code: "A001", name: "サブ倉庫の第1倉庫" },
           headers: auth_headers, as: :json
    }.to change { Location.count }.by(1)
    expect(response).to have_http_status(:created)
    expect(response_json["warehouse_code"]).to eq("SUB")
  end

  it "create without name is unprocessable" do
    expect {
      post api_v1_warehouse_locations_path("MAIN"),
           params: { code: "B002" },
           headers: auth_headers, as: :json
    }.not_to change { Location.count }
    expect(response).to have_http_status(:unprocessable_entity)
    expect(response_json["errors"]).to eq([ "name: can't be blank" ])
  end

  # ---- 参照 ----

  it "show returns the location" do
    get api_v1_warehouse_location_path("MAIN", "A001"), headers: auth_headers, as: :json
    expect(response).to have_http_status(:success)

    body = response_json
    expect(body["code"]).to eq("A001")
    expect(body["name"]).to eq("第1倉庫")
    expect(body["warehouse_code"]).to eq("MAIN")
  end

  it "show location under another warehouse is not found" do
    get api_v1_warehouse_location_path("SUB", "A001"), headers: auth_headers, as: :json
    expect(response).to have_http_status(:not_found)
    expect(response_json["errors"]).to eq([ "ロケーションコード A001 のロケーションが見つかりません" ])
  end

  # ---- 更新 ----

  it "update changes name and ignores code" do
    patch api_v1_warehouse_location_path("MAIN", "A001"),
          params: { code: "ZZZ", name: "第1倉庫（改）" },
          headers: auth_headers, as: :json
    expect(response).to have_http_status(:success)

    body = response_json
    expect(body["code"]).to eq("A001")
    expect(body["name"]).to eq("第1倉庫（改）")
    expect(locations(:a001).reload.name).to eq("第1倉庫（改）")
  end

  it "update with a blank name is unprocessable" do
    patch api_v1_warehouse_location_path("MAIN", "A001"),
          params: { name: "" },
          headers: auth_headers, as: :json
    expect(response).to have_http_status(:unprocessable_entity)
    expect(response_json["errors"]).to eq([ "name: can't be blank" ])
    expect(locations(:a001).reload.name).to eq("第1倉庫")
  end

  it "update location under another warehouse is not found" do
    patch api_v1_warehouse_location_path("SUB", "A001"),
          params: { name: "変更不可" },
          headers: auth_headers, as: :json
    expect(response).to have_http_status(:not_found)
    expect(response_json["errors"]).to eq([ "ロケーションコード A001 のロケーションが見つかりません" ])
  end

  # ---- 削除 ----

  it "delete location without shelves removes it" do
    location = Location.create!(warehouse: warehouses(:main), code: "DEL", name: "削除用")
    expect {
      delete api_v1_warehouse_location_path("MAIN", location.code),
             headers: auth_headers, as: :json
    }.to change { Location.count }.by(-1)
    expect(response).to have_http_status(:success)
    expect(response_json["code"]).to eq("DEL")
  end

  it "delete location with shelves is conflict" do
    expect {
      delete api_v1_warehouse_location_path("MAIN", "A001"),
             headers: auth_headers, as: :json
    }.not_to change { Location.count }
    expect(response).to have_http_status(:conflict)
    expect(response_json["errors"]).to eq([ "棚が存在するロケーションは削除できません" ])
  end

  it "delete unknown location is not found" do
    delete api_v1_warehouse_location_path("MAIN", "NOPE"), headers: auth_headers, as: :json
    expect(response).to have_http_status(:not_found)
    expect(response_json["errors"]).to eq([ "ロケーションコード NOPE のロケーションが見つかりません" ])
  end
end
