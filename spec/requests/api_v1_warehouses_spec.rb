# frozen_string_literal: true

require "rails_helper"

# 外部連携用の倉庫マスターAPI（/api/v1/warehouses）のリクエストスペック。
# 仕様は docs/specs/warehouse-system/api-masters.md を参照。
RSpec.describe "Api::V1 warehouses" do
  include ApiKeyAuth

  # ---- 認証 ----

  it "request without api key is unauthorized" do
    get api_v1_warehouses_path, as: :json
    expect(response).to have_http_status(:unauthorized)
    expect(response_json["errors"]).to eq([ "認証に失敗しました" ])
  end

  # ---- 一覧 ----

  it "index returns warehouses with pagination" do
    get api_v1_warehouses_path, headers: auth_headers, as: :json
    expect(response).to have_http_status(:success)

    body = response_json
    expect(body["warehouses"].map { |w| w["code"] }).to eq(%w[MAIN SUB])
    expect(body["pagination"]).to eq({ "page" => 1, "total_pages" => 1, "total_count" => 2 })
  end

  # ---- 登録 ----

  it "create warehouse returns 201" do
    expect {
      post api_v1_warehouses_path, params: { code: "WEST", name: "西倉庫" },
           headers: auth_headers, as: :json
    }.to change { Warehouse.count }.by(1)
    expect(response).to have_http_status(:created)
    expect(response_json).to eq({ "code" => "WEST", "name" => "西倉庫" })
  end

  it "create with duplicate code is unprocessable" do
    expect {
      post api_v1_warehouses_path, params: { code: "MAIN", name: "重複倉庫" },
           headers: auth_headers, as: :json
    }.not_to change { Warehouse.count }
    expect(response).to have_http_status(:unprocessable_entity)
    expect(response_json["errors"]).to eq([ "code: has already been taken" ])
  end

  it "create without name is unprocessable" do
    expect {
      post api_v1_warehouses_path, params: { code: "NONAME" },
           headers: auth_headers, as: :json
    }.not_to change { Warehouse.count }
    expect(response).to have_http_status(:unprocessable_entity)
    expect(response_json["errors"]).to eq([ "name: can't be blank" ])
  end

  # ---- 参照 ----

  it "show returns the warehouse" do
    get api_v1_warehouse_path("MAIN"), headers: auth_headers, as: :json
    expect(response).to have_http_status(:success)
    expect(response_json).to eq({ "code" => "MAIN", "name" => "メイン倉庫" })
  end

  it "show with unknown code is not found" do
    get api_v1_warehouse_path("NOPE"), headers: auth_headers, as: :json
    expect(response).to have_http_status(:not_found)
    expect(response_json["errors"]).to eq([ "倉庫コード NOPE の倉庫が見つかりません" ])
  end

  # ---- 更新 ----

  it "update changes name and ignores code" do
    patch api_v1_warehouse_path("MAIN"),
          params: { code: "CHANGED", name: "本社倉庫" },
          headers: auth_headers, as: :json
    expect(response).to have_http_status(:success)
    expect(response_json).to eq({ "code" => "MAIN", "name" => "本社倉庫" })
    expect(warehouses(:main).reload.name).to eq("本社倉庫")
  end

  it "update with a blank name is unprocessable" do
    patch api_v1_warehouse_path("MAIN"),
          params: { name: "" },
          headers: auth_headers, as: :json
    expect(response).to have_http_status(:unprocessable_entity)
    expect(response_json["errors"]).to eq([ "name: can't be blank" ])
    expect(warehouses(:main).reload.name).to eq("メイン倉庫")
  end

  it "update unknown warehouse is not found" do
    patch api_v1_warehouse_path("NOPE"),
          params: { name: "誰か" },
          headers: auth_headers, as: :json
    expect(response).to have_http_status(:not_found)
    expect(response_json["errors"]).to eq([ "倉庫コード NOPE の倉庫が見つかりません" ])
  end

  # ---- 削除 ----

  it "delete warehouse without locations removes it" do
    expect {
      delete api_v1_warehouse_path("SUB"), headers: auth_headers, as: :json
    }.to change { Warehouse.count }.by(-1)
    expect(response).to have_http_status(:success)
    expect(response_json["code"]).to eq("SUB")
  end

  it "delete warehouse with locations is conflict" do
    expect {
      delete api_v1_warehouse_path("MAIN"), headers: auth_headers, as: :json
    }.not_to change { Warehouse.count }
    expect(response).to have_http_status(:conflict)
    expect(response_json["errors"]).to eq([ "ロケーションが存在する倉庫は削除できません", "入庫予定が存在する倉庫は削除できません" ])
  end

  it "delete unknown warehouse is not found" do
    delete api_v1_warehouse_path("NOPE"), headers: auth_headers, as: :json
    expect(response).to have_http_status(:not_found)
    expect(response_json["errors"]).to eq([ "倉庫コード NOPE の倉庫が見つかりません" ])
  end
end
