# frozen_string_literal: true

# マスターAPI（/api/v1 の warehouses / suppliers / locations / shelves /
# products）に共通する契約の shared_examples。
# 仕様は docs/specs/warehouse-system/api-masters.md を参照。
#
# 利用側は次の let を定義すること:
#   model_class / collection_path / collection_key / index_codes
#   create_params / created_code / duplicate_params
#   invalid_create_params / invalid_create_errors（errors 配列の完全一致）
#   existing_code / existing_name / show_path
#   unknown_show_path / unknown_show_errors
#   update_path / update_params / updated_name
#   unknown_update_path / unknown_update_errors
#   deletable_delete_path / deleted_code
#   conflict_delete_path / conflict_errors
#   unknown_delete_path / unknown_delete_errors
# リソース固有の追加検証は index_extra / create_extra / show_extra /
# update_extra に proc を渡すと、共通検証の後に実行される。
RSpec.shared_examples "master api" do |resource|
  def run_extra(name)
    instance_exec(&send(name)) if respond_to?(name) && send(name)
  end

  it "request without api key is unauthorized" do
    get collection_path, as: :json
    expect(response).to have_http_status(:unauthorized)
    expect(response_json["errors"]).to eq([ "認証に失敗しました" ])
  end

  it "index returns #{resource} with pagination" do
    get collection_path, headers: auth_headers, as: :json
    expect(response).to have_http_status(:success)

    body = response_json
    expect(body[collection_key].map { |record| record["code"] }).to eq(index_codes)
    expect(body["pagination"]).to eq(
      { "page" => 1, "total_pages" => 1, "total_count" => index_codes.size }
    )
    run_extra(:index_extra)
  end

  it "create #{resource} returns 201" do
    expect {
      post collection_path, params: create_params, headers: auth_headers, as: :json
    }.to change { model_class.count }.by(1)
    expect(response).to have_http_status(:created)
    expect(response_json["code"]).to eq(created_code)
    run_extra(:create_extra)
  end

  it "create with duplicate code is unprocessable" do
    expect {
      post collection_path, params: duplicate_params, headers: auth_headers, as: :json
    }.not_to change { model_class.count }
    expect(response).to have_http_status(:unprocessable_entity)
    expect(response_json["errors"]).to eq([ "code: has already been taken" ])
  end

  it "create with invalid params is unprocessable" do
    expect {
      post collection_path, params: invalid_create_params, headers: auth_headers, as: :json
    }.not_to change { model_class.count }
    expect(response).to have_http_status(:unprocessable_entity)
    expect(response_json["errors"]).to eq(invalid_create_errors)
  end

  it "show returns the #{resource}" do
    get show_path, headers: auth_headers, as: :json
    expect(response).to have_http_status(:success)
    expect(response_json["code"]).to eq(existing_code)
    expect(response_json["name"]).to eq(existing_name)
    run_extra(:show_extra)
  end

  it "show with unknown code is not found" do
    get unknown_show_path, headers: auth_headers, as: :json
    expect(response).to have_http_status(:not_found)
    expect(response_json["errors"]).to eq(unknown_show_errors)
  end

  it "update changes name and ignores code" do
    patch update_path, params: update_params, headers: auth_headers, as: :json
    expect(response).to have_http_status(:success)
    expect(response_json["code"]).to eq(existing_code)
    expect(response_json["name"]).to eq(updated_name)
    run_extra(:update_extra)
  end

  it "update unknown #{resource} is not found" do
    patch unknown_update_path, params: { name: "誰か" }, headers: auth_headers, as: :json
    expect(response).to have_http_status(:not_found)
    expect(response_json["errors"]).to eq(unknown_update_errors)
  end

  it "delete unused #{resource} removes it" do
    # deletable_delete_path の let が削除用レコードを作る場合があるため、
    # 件数の測定前に評価しておく
    path = deletable_delete_path
    expect {
      delete path, headers: auth_headers, as: :json
    }.to change { model_class.count }.by(-1)
    expect(response).to have_http_status(:success)
    expect(response_json["code"]).to eq(deleted_code)
  end

  it "delete #{resource} in use is conflict" do
    expect {
      delete conflict_delete_path, headers: auth_headers, as: :json
    }.not_to change { model_class.count }
    expect(response).to have_http_status(:conflict)
    expect(response_json["errors"]).to eq(conflict_errors)
  end

  it "delete unknown #{resource} is not found" do
    delete unknown_delete_path, headers: auth_headers, as: :json
    expect(response).to have_http_status(:not_found)
    expect(response_json["errors"]).to eq(unknown_delete_errors)
  end
end
