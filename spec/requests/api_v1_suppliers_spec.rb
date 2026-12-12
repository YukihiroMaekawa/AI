# frozen_string_literal: true

require "rails_helper"

# 外部連携用の仕入先マスターAPI（/api/v1/suppliers）のリクエストスペック。
# 仕様は docs/specs/warehouse-system/api-masters.md を参照。
RSpec.describe "Api::V1 suppliers" do
  include ApiKeyAuth

  # ---- 認証 ----

  it "request without api key is unauthorized" do
    get api_v1_suppliers_path, as: :json
    expect(response).to have_http_status(:unauthorized)
    expect(response_json["errors"]).to eq([ "認証に失敗しました" ])
  end

  # ---- 一覧 ----

  it "index returns suppliers with pagination" do
    get api_v1_suppliers_path, headers: auth_headers, as: :json
    expect(response).to have_http_status(:success)

    body = response_json
    expect(body["suppliers"].map { |s| s["code"] }).to eq(%w[SUP-001 SUP-002])
    expect(body["pagination"]).to eq({ "page" => 1, "total_pages" => 1, "total_count" => 2 })
  end

  # ---- 登録 ----

  it "create supplier returns 201" do
    expect {
      post api_v1_suppliers_path,
           params: { code: "SUP-100", name: "仕入先X", address: "北海道札幌市3-3-3" },
           headers: auth_headers, as: :json
    }.to change { Supplier.count }.by(1)
    expect(response).to have_http_status(:created)
    expect(response_json).to eq({ "code" => "SUP-100", "name" => "仕入先X",
                                  "address" => "北海道札幌市3-3-3" })
  end

  it "create with duplicate code is unprocessable" do
    expect {
      post api_v1_suppliers_path, params: { code: "SUP-001", name: "重複仕入先" },
           headers: auth_headers, as: :json
    }.not_to change { Supplier.count }
    expect(response).to have_http_status(:unprocessable_entity)
    expect(response_json["errors"]).to eq([ "code: has already been taken" ])
  end

  it "create without name is unprocessable" do
    expect {
      post api_v1_suppliers_path, params: { code: "SUP-101" },
           headers: auth_headers, as: :json
    }.not_to change { Supplier.count }
    expect(response).to have_http_status(:unprocessable_entity)
    expect(response_json["errors"]).to eq([ "name: can't be blank" ])
  end

  # ---- 参照 ----

  it "show returns the supplier" do
    get api_v1_supplier_path("SUP-001"), headers: auth_headers, as: :json
    expect(response).to have_http_status(:success)
    expect(response_json).to eq({ "code" => "SUP-001", "name" => "仕入先A",
                                  "address" => "東京都千代田区1-1-1" })
  end

  it "show with unknown code is not found" do
    get api_v1_supplier_path("NOPE"), headers: auth_headers, as: :json
    expect(response).to have_http_status(:not_found)
    expect(response_json["errors"]).to eq([ "仕入先コード NOPE の仕入先が見つかりません" ])
  end

  # ---- 更新 ----

  it "update changes name and address and ignores code" do
    patch api_v1_supplier_path("SUP-001"),
          params: { code: "CHANGED", name: "仕入先A改", address: "東京都港区4-4-4" },
          headers: auth_headers, as: :json
    expect(response).to have_http_status(:success)
    expect(response_json).to eq({ "code" => "SUP-001", "name" => "仕入先A改",
                                  "address" => "東京都港区4-4-4" })
    expect(suppliers(:sup_one).reload.name).to eq("仕入先A改")
  end

  it "update with a blank name is unprocessable" do
    patch api_v1_supplier_path("SUP-001"),
          params: { name: "" },
          headers: auth_headers, as: :json
    expect(response).to have_http_status(:unprocessable_entity)
    expect(response_json["errors"]).to eq([ "name: can't be blank" ])
    expect(suppliers(:sup_one).reload.name).to eq("仕入先A")
  end

  it "update unknown supplier is not found" do
    patch api_v1_supplier_path("NOPE"),
          params: { name: "誰か" },
          headers: auth_headers, as: :json
    expect(response).to have_http_status(:not_found)
    expect(response_json["errors"]).to eq([ "仕入先コード NOPE の仕入先が見つかりません" ])
  end

  # ---- 削除 ----

  it "delete supplier without inbound schedules removes it" do
    supplier = Supplier.create!(code: "SUP-200", name: "未使用仕入先")
    expect {
      delete api_v1_supplier_path(supplier.code), headers: auth_headers, as: :json
    }.to change { Supplier.count }.by(-1)
    expect(response).to have_http_status(:success)
    expect(response_json["code"]).to eq("SUP-200")
  end

  it "delete supplier with inbound schedules is conflict" do
    expect {
      delete api_v1_supplier_path("SUP-001"), headers: auth_headers, as: :json
    }.not_to change { Supplier.count }
    expect(response).to have_http_status(:conflict)
    expect(response_json["errors"]).to eq([ "入庫予定が存在する仕入先は削除できません" ])
  end

  it "delete unknown supplier is not found" do
    delete api_v1_supplier_path("NOPE"), headers: auth_headers, as: :json
    expect(response).to have_http_status(:not_found)
    expect(response_json["errors"]).to eq([ "仕入先コード NOPE の仕入先が見つかりません" ])
  end
end
