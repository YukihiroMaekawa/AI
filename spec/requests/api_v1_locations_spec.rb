# frozen_string_literal: true

require "rails_helper"

# 外部連携用のロケーションマスターAPI
# （/api/v1/warehouses/:warehouse_code/locations）のリクエストスペック。
# 共通契約は spec/support/master_api_examples.rb、仕様は
# docs/specs/warehouse-system/api-masters.md を参照。
RSpec.describe "Api::V1 locations" do
  include ApiKeyAuth

  let(:model_class) { Location }
  let(:collection_path) { api_v1_warehouse_locations_path("MAIN") }
  let(:collection_key) { "locations" }
  let(:index_codes) { %w[A001 A002] }
  let(:index_extra) { -> { expect(response_json["locations"].first["warehouse_code"]).to eq("MAIN") } }
  let(:create_params) { { code: "B001", name: "第3倉庫", priority: 10 } }
  let(:created_code) { "B001" }
  let(:create_extra) do
    lambda {
      expect(response_json["warehouse_code"]).to eq("MAIN")
      expect(response_json["priority"]).to eq(10)
      expect(Location.find_by!(code: "B001").warehouse).to eq(warehouses(:main))
    }
  end
  let(:duplicate_params) { { code: "A001", name: "重複ロケーション" } }
  let(:invalid_create_params) { { code: "B002" } }
  let(:invalid_create_errors) { [ "name: can't be blank" ] }
  let(:existing_code) { "A001" }
  let(:existing_name) { "第1倉庫" }
  let(:show_path) { api_v1_warehouse_location_path("MAIN", "A001") }
  let(:show_extra) { -> { expect(response_json["warehouse_code"]).to eq("MAIN") } }
  let(:unknown_show_path) { api_v1_warehouse_location_path("SUB", "A001") }
  let(:unknown_show_errors) { [ "ロケーションコード A001 のロケーションが見つかりません" ] }
  let(:update_path) { api_v1_warehouse_location_path("MAIN", "A001") }
  let(:update_params) { { code: "ZZZ", name: "第1倉庫（改）", priority: 5 } }
  let(:updated_name) { "第1倉庫（改）" }
  let(:update_extra) do
    lambda {
      expect(locations(:a001).reload.name).to eq("第1倉庫（改）")
      expect(locations(:a001).priority).to eq(5)
      expect(response_json["priority"]).to eq(5)
    }
  end
  let(:unknown_update_path) { api_v1_warehouse_location_path("SUB", "A001") }
  let(:unknown_update_errors) { [ "ロケーションコード A001 のロケーションが見つかりません" ] }
  let(:deletable_delete_path) do
    location = Location.create!(warehouse: warehouses(:main), code: "DEL", name: "削除用")
    api_v1_warehouse_location_path("MAIN", location.code)
  end
  let(:deleted_code) { "DEL" }
  let(:conflict_delete_path) { api_v1_warehouse_location_path("MAIN", "A001") }
  let(:conflict_errors) { [ "棚が存在するロケーションは削除できません" ] }
  let(:unknown_delete_path) { api_v1_warehouse_location_path("MAIN", "NOPE") }
  let(:unknown_delete_errors) { [ "ロケーションコード NOPE のロケーションが見つかりません" ] }

  it_behaves_like "master api", "locations"

  it "index with unknown warehouse is not found" do
    get api_v1_warehouse_locations_path("NOPE"), headers: auth_headers, as: :json
    expect(response).to have_http_status(:not_found)
    expect(response_json["errors"]).to eq([ "倉庫コード NOPE の倉庫が見つかりません" ])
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

  it "create without priority defaults to 100 and invalid priority is unprocessable" do
    post api_v1_warehouse_locations_path("MAIN"),
         params: { code: "B010", name: "既定優先順位" },
         headers: auth_headers, as: :json
    expect(response).to have_http_status(:created)
    expect(response_json["priority"]).to eq(100)

    post api_v1_warehouse_locations_path("MAIN"),
         params: { code: "B011", name: "不正優先順位", priority: 0 },
         headers: auth_headers, as: :json
    expect(response).to have_http_status(:unprocessable_entity)
    expect(response_json["errors"]).to eq([ "priority: must be greater than 0" ])
  end

  it "update with a blank name is unprocessable" do
    patch api_v1_warehouse_location_path("MAIN", "A001"),
          params: { name: "" },
          headers: auth_headers, as: :json
    expect(response).to have_http_status(:unprocessable_entity)
    expect(response_json["errors"]).to eq([ "name: can't be blank" ])
    expect(locations(:a001).reload.name).to eq("第1倉庫")
  end
end
