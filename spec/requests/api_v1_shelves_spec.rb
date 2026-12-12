# frozen_string_literal: true

require "rails_helper"

# 外部連携用の棚マスターAPI
# （/api/v1/warehouses/:warehouse_code/locations/:location_code/shelves）
# のリクエストスペック。共通契約は spec/support/master_api_examples.rb、
# 仕様は docs/specs/warehouse-system/api-masters.md を参照。
RSpec.describe "Api::V1 shelves" do
  include ApiKeyAuth

  def shelves_path(warehouse_code = "MAIN", location_code = "A001")
    api_v1_warehouse_location_shelves_path(warehouse_code, location_code)
  end

  def shelf_path(warehouse_code, location_code, code)
    api_v1_warehouse_location_shelf_path(warehouse_code, location_code, code)
  end

  let(:model_class) { Shelf }
  let(:collection_path) { shelves_path }
  let(:collection_key) { "shelves" }
  let(:index_codes) { %w[001 002] }
  let(:index_extra) do
    lambda {
      expect(response_json["shelves"].first["warehouse_code"]).to eq("MAIN")
      expect(response_json["shelves"].first["location_code"]).to eq("A001")
    }
  end
  let(:create_params) { { code: "003", name: "中段" } }
  let(:created_code) { "003" }
  let(:create_extra) do
    lambda {
      expect(response_json["name"]).to eq("中段")
      expect(response_json["location_code"]).to eq("A001")
    }
  end
  let(:duplicate_params) { { code: "001", name: "重複棚" } }
  let(:invalid_create_params) { { name: "コードなし" } }
  let(:invalid_create_errors) { [ "code: can't be blank" ] }
  let(:existing_code) { "001" }
  let(:existing_name) { "上段" }
  let(:show_path) { shelf_path("MAIN", "A001", "001") }
  let(:show_extra) do
    lambda {
      expect(response_json["warehouse_code"]).to eq("MAIN")
      expect(response_json["location_code"]).to eq("A001")
    }
  end
  # 棚コード 002 は A001 にだけ存在する
  let(:unknown_show_path) { shelf_path("MAIN", "A002", "002") }
  let(:unknown_show_errors) { [ "棚コード 002 の棚が見つかりません" ] }
  let(:update_path) { shelf_path("MAIN", "A001", "001") }
  let(:update_params) { { code: "999", name: "最上段" } }
  let(:updated_name) { "最上段" }
  let(:update_extra) { -> { expect(shelves(:a001_001).reload.name).to eq("最上段") } }
  let(:unknown_update_path) { shelf_path("MAIN", "A002", "002") }
  let(:unknown_update_errors) { [ "棚コード 002 の棚が見つかりません" ] }
  let(:deletable_delete_path) do
    shelf = Shelf.create!(location: locations(:a001), code: "DEL", name: "削除用")
    shelf_path("MAIN", "A001", shelf.code)
  end
  let(:deleted_code) { "DEL" }
  let(:conflict_delete_path) { shelf_path("MAIN", "A001", "001") }
  let(:conflict_errors) do
    [ "在庫が存在する棚は削除できません", "入庫実績が存在する棚は削除できません" ]
  end
  let(:unknown_delete_path) { shelf_path("MAIN", "A001", "NOPE") }
  let(:unknown_delete_errors) { [ "棚コード NOPE の棚が見つかりません" ] }

  it_behaves_like "master api", "shelves"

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

  it "create with same code in another location succeeds" do
    expect {
      post shelves_path("MAIN", "A002"), params: { code: "002", name: "別ロケの棚" },
           headers: auth_headers, as: :json
    }.to change { Shelf.count }.by(1)
    expect(response).to have_http_status(:created)
    expect(response_json["location_code"]).to eq("A002")
  end
end
