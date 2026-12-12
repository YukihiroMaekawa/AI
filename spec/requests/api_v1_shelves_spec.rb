# frozen_string_literal: true

require "rails_helper"

# 外部連携用の棚マスターAPI
# （/api/v1/warehouses/:warehouse_code/locations/:location_code/shelves）
# のリクエストスペック。
# 仕様は docs/specs/warehouse-system/api-masters.md を参照。
RSpec.describe "Api::V1 shelves" do
  include ApiKeyAuth

  def shelves_path(warehouse_code = "MAIN", location_code = "A001")
    api_v1_warehouse_location_shelves_path(warehouse_code, location_code)
  end

  def shelf_path(warehouse_code, location_code, code)
    api_v1_warehouse_location_shelf_path(warehouse_code, location_code, code)
  end

  # ---- 認証 ----

  it "request without api key is unauthorized" do
    get shelves_path, as: :json
    expect(response).to have_http_status(:unauthorized)
    expect(response_json["errors"]).to eq([ "認証に失敗しました" ])
  end

  # ---- 一覧 ----

  it "index returns shelves of the location with pagination" do
    get shelves_path, headers: auth_headers, as: :json
    expect(response).to have_http_status(:success)

    body = response_json
    expect(body["shelves"].map { |s| s["code"] }).to eq(%w[001 002])
    expect(body["shelves"].first["warehouse_code"]).to eq("MAIN")
    expect(body["shelves"].first["location_code"]).to eq("A001")
    expect(body["pagination"]).to eq({ "page" => 1, "total_pages" => 1, "total_count" => 2 })
  end

  it "index under location of another warehouse is not found" do
    get shelves_path("SUB", "A001"), headers: auth_headers, as: :json
    expect(response).to have_http_status(:not_found)
    expect(response_json["errors"]).to eq([ "ロケーションコード A001 のロケーションが見つかりません" ])
  end

  it "index with unknown warehouse is not found" do
    get shelves_path("NOPE", "A001"), headers: auth_headers, as: :json
    expect(response).to have_http_status(:not_found)
    expect(response_json["errors"]).to eq([ "倉庫コード NOPE の倉庫が見つかりません" ])
  end

  # ---- 登録 ----

  it "create shelf returns 201" do
    expect {
      post shelves_path, params: { code: "003", name: "中段" },
           headers: auth_headers, as: :json
    }.to change { Shelf.count }.by(1)
    expect(response).to have_http_status(:created)

    body = response_json
    expect(body["code"]).to eq("003")
    expect(body["name"]).to eq("中段")
    expect(body["location_code"]).to eq("A001")
  end

  it "create with duplicate code in same location is unprocessable" do
    expect {
      post shelves_path, params: { code: "001", name: "重複棚" },
           headers: auth_headers, as: :json
    }.not_to change { Shelf.count }
    expect(response).to have_http_status(:unprocessable_entity)
    expect(response_json["errors"]).to eq([ "code: has already been taken" ])
  end

  it "create with same code in another location succeeds" do
    expect {
      post shelves_path("MAIN", "A002"), params: { code: "002", name: "別ロケの棚" },
           headers: auth_headers, as: :json
    }.to change { Shelf.count }.by(1)
    expect(response).to have_http_status(:created)
    expect(response_json["location_code"]).to eq("A002")
  end

  it "create without code is unprocessable" do
    expect {
      post shelves_path, params: { name: "コードなし" },
           headers: auth_headers, as: :json
    }.not_to change { Shelf.count }
    expect(response).to have_http_status(:unprocessable_entity)
    expect(response_json["errors"]).to eq([ "code: can't be blank" ])
  end

  # ---- 参照 ----

  it "show returns the shelf" do
    get shelf_path("MAIN", "A001", "001"), headers: auth_headers, as: :json
    expect(response).to have_http_status(:success)

    body = response_json
    expect(body["code"]).to eq("001")
    expect(body["name"]).to eq("上段")
    expect(body["warehouse_code"]).to eq("MAIN")
    expect(body["location_code"]).to eq("A001")
  end

  it "show shelf under another location is not found" do
    # 棚コード 002 は A001 にだけ存在する
    get shelf_path("MAIN", "A002", "002"), headers: auth_headers, as: :json
    expect(response).to have_http_status(:not_found)
    expect(response_json["errors"]).to eq([ "棚コード 002 の棚が見つかりません" ])
  end

  # ---- 更新 ----

  it "update changes name and ignores code" do
    patch shelf_path("MAIN", "A001", "001"),
          params: { code: "999", name: "最上段" },
          headers: auth_headers, as: :json
    expect(response).to have_http_status(:success)

    body = response_json
    expect(body["code"]).to eq("001")
    expect(body["name"]).to eq("最上段")
    expect(shelves(:a001_001).reload.name).to eq("最上段")
  end

  it "update shelf under another location is not found" do
    patch shelf_path("MAIN", "A002", "002"),
          params: { name: "変更不可" },
          headers: auth_headers, as: :json
    expect(response).to have_http_status(:not_found)
    expect(response_json["errors"]).to eq([ "棚コード 002 の棚が見つかりません" ])
  end

  # ---- 削除 ----

  it "delete shelf without stocks removes it" do
    shelf = Shelf.create!(location: locations(:a001), code: "DEL", name: "削除用")
    expect {
      delete shelf_path("MAIN", "A001", shelf.code), headers: auth_headers, as: :json
    }.to change { Shelf.count }.by(-1)
    expect(response).to have_http_status(:success)
    expect(response_json["code"]).to eq("DEL")
  end

  it "delete shelf with stocks is conflict" do
    expect {
      delete shelf_path("MAIN", "A001", "001"), headers: auth_headers, as: :json
    }.not_to change { Shelf.count }
    expect(response).to have_http_status(:conflict)
    expect(response_json["errors"]).to eq([ "在庫が存在する棚は削除できません", "入庫実績が存在する棚は削除できません" ])
  end

  it "delete unknown shelf is not found" do
    delete shelf_path("MAIN", "A001", "NOPE"), headers: auth_headers, as: :json
    expect(response).to have_http_status(:not_found)
    expect(response_json["errors"]).to eq([ "棚コード NOPE の棚が見つかりません" ])
  end
end
