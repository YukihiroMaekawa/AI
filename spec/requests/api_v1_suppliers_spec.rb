# frozen_string_literal: true

require "rails_helper"

# 外部連携用の仕入先マスターAPI（/api/v1/suppliers）のリクエストスペック。
# 共通契約は spec/support/master_api_examples.rb、仕様は
# docs/specs/warehouse-system/api-masters.md を参照。
RSpec.describe "Api::V1 suppliers" do
  include ApiKeyAuth

  let(:model_class) { Supplier }
  let(:collection_path) { api_v1_suppliers_path }
  let(:collection_key) { "suppliers" }
  let(:index_codes) { %w[SUP-001 SUP-002] }
  let(:create_params) { { code: "SUP-100", name: "仕入先X", address: "北海道札幌市3-3-3" } }
  let(:created_code) { "SUP-100" }
  let(:create_extra) do
    lambda {
      expect(response_json).to eq({ "code" => "SUP-100", "name" => "仕入先X",
                                    "address" => "北海道札幌市3-3-3", "closing_day" => 31,
                                    "payment_destinations" => [] })
    }
  end
  let(:duplicate_params) { { code: "SUP-001", name: "重複仕入先" } }
  let(:invalid_create_params) { { code: "SUP-101" } }
  let(:invalid_create_errors) { [ "name: can't be blank" ] }
  let(:existing_code) { "SUP-001" }
  let(:existing_name) { "仕入先A" }
  let(:show_path) { api_v1_supplier_path("SUP-001") }
  let(:show_extra) do
    lambda {
      expect(response_json).to eq({ "code" => "SUP-001", "name" => "仕入先A",
                                    "address" => "東京都千代田区1-1-1", "closing_day" => 31,
                                    "payment_destinations" => [] })
    }
  end
  let(:unknown_show_path) { api_v1_supplier_path("NOPE") }
  let(:unknown_show_errors) { [ "仕入先コード NOPE の仕入先が見つかりません" ] }
  let(:update_path) { api_v1_supplier_path("SUP-001") }
  let(:update_params) { { code: "CHANGED", name: "仕入先A改", address: "東京都港区4-4-4" } }
  let(:updated_name) { "仕入先A改" }
  let(:update_extra) do
    lambda {
      expect(response_json).to eq({ "code" => "SUP-001", "name" => "仕入先A改",
                                    "address" => "東京都港区4-4-4", "closing_day" => 31,
                                    "payment_destinations" => [] })
      expect(suppliers(:sup_one).reload.name).to eq("仕入先A改")
    }
  end
  let(:unknown_update_path) { api_v1_supplier_path("NOPE") }
  let(:unknown_update_errors) { [ "仕入先コード NOPE の仕入先が見つかりません" ] }
  let(:deletable_delete_path) do
    api_v1_supplier_path(Supplier.create!(code: "SUP-200", name: "未使用仕入先").code)
  end
  let(:deleted_code) { "SUP-200" }
  let(:conflict_delete_path) { api_v1_supplier_path("SUP-001") }
  let(:conflict_errors) { [ "入庫予定が存在する仕入先は削除できません" ] }
  let(:unknown_delete_path) { api_v1_supplier_path("NOPE") }
  let(:unknown_delete_errors) { [ "仕入先コード NOPE の仕入先が見つかりません" ] }

  it_behaves_like "master api", "suppliers"

  it "create and update accept closing_day" do
    post api_v1_suppliers_path,
         params: { code: "SUP-300", name: "締め日仕入先", closing_day: 20 },
         headers: auth_headers, as: :json
    expect(response).to have_http_status(:created)
    expect(response_json["closing_day"]).to eq(20)

    patch api_v1_supplier_path("SUP-300"),
          params: { closing_day: 15 }, headers: auth_headers, as: :json
    expect(response_json["closing_day"]).to eq(15)
    expect(Supplier.find_by!(code: "SUP-300").closing_day).to eq(15)

    patch api_v1_supplier_path("SUP-300"),
          params: { closing_day: 32 }, headers: auth_headers, as: :json
    expect(response).to have_http_status(:unprocessable_entity)
    expect(Supplier.find_by!(code: "SUP-300").closing_day).to eq(15)
  end

  it "update with a blank name is unprocessable" do
    patch api_v1_supplier_path("SUP-001"),
          params: { name: "" },
          headers: auth_headers, as: :json
    expect(response).to have_http_status(:unprocessable_entity)
    expect(response_json["errors"]).to eq([ "name: can't be blank" ])
    expect(suppliers(:sup_one).reload.name).to eq("仕入先A")
  end
end
