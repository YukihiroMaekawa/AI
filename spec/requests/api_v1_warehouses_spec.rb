# frozen_string_literal: true

require "rails_helper"

# 外部連携用の倉庫マスターAPI（/api/v1/warehouses）のリクエストスペック。
# 共通契約は spec/support/master_api_examples.rb、仕様は
# docs/specs/warehouse-system/api-masters.md を参照。
RSpec.describe "Api::V1 warehouses" do
  include ApiKeyAuth

  let(:model_class) { Warehouse }
  let(:collection_path) { api_v1_warehouses_path }
  let(:collection_key) { "warehouses" }
  let(:index_codes) { %w[MAIN SUB] }
  let(:create_params) { { code: "WEST", name: "西倉庫" } }
  let(:created_code) { "WEST" }
  let(:create_extra) { -> { expect(response_json).to eq({ "code" => "WEST", "name" => "西倉庫" }) } }
  let(:duplicate_params) { { code: "MAIN", name: "重複倉庫" } }
  let(:invalid_create_params) { { code: "NONAME" } }
  let(:invalid_create_errors) { [ "name: can't be blank" ] }
  let(:existing_code) { "MAIN" }
  let(:existing_name) { "メイン倉庫" }
  let(:show_path) { api_v1_warehouse_path("MAIN") }
  let(:show_extra) { -> { expect(response_json).to eq({ "code" => "MAIN", "name" => "メイン倉庫" }) } }
  let(:unknown_show_path) { api_v1_warehouse_path("NOPE") }
  let(:unknown_show_errors) { [ "倉庫コード NOPE の倉庫が見つかりません" ] }
  let(:update_path) { api_v1_warehouse_path("MAIN") }
  let(:update_params) { { code: "CHANGED", name: "本社倉庫" } }
  let(:updated_name) { "本社倉庫" }
  let(:update_extra) do
    lambda {
      expect(response_json).to eq({ "code" => "MAIN", "name" => "本社倉庫" })
      expect(warehouses(:main).reload.name).to eq("本社倉庫")
    }
  end
  let(:unknown_update_path) { api_v1_warehouse_path("NOPE") }
  let(:unknown_update_errors) { [ "倉庫コード NOPE の倉庫が見つかりません" ] }
  let(:deletable_delete_path) { api_v1_warehouse_path("SUB") }
  let(:deleted_code) { "SUB" }
  let(:conflict_delete_path) { api_v1_warehouse_path("MAIN") }
  let(:conflict_errors) do
    [ "ロケーションが存在する倉庫は削除できません", "入庫予定が存在する倉庫は削除できません" ]
  end
  let(:unknown_delete_path) { api_v1_warehouse_path("NOPE") }
  let(:unknown_delete_errors) { [ "倉庫コード NOPE の倉庫が見つかりません" ] }

  it_behaves_like "master api", "warehouses"

  it "update with a blank name is unprocessable" do
    patch api_v1_warehouse_path("MAIN"),
          params: { name: "" },
          headers: auth_headers, as: :json
    expect(response).to have_http_status(:unprocessable_entity)
    expect(response_json["errors"]).to eq([ "name: can't be blank" ])
    expect(warehouses(:main).reload.name).to eq("メイン倉庫")
  end
end
