# frozen_string_literal: true

require "rails_helper"

# 外部連携用の顧客マスターAPI（/api/v1/customers）のリクエストスペック。
# 共通契約は spec/support/master_api_examples.rb、仕様は
# docs/specs/warehouse-system/api-masters.md を参照。
RSpec.describe "Api::V1 customers" do
  include ApiKeyAuth

  let(:model_class) { Customer }
  let(:collection_path) { api_v1_customers_path }
  let(:collection_key) { "customers" }
  let(:index_codes) { %w[CUS-001 CUS-002] }
  let(:create_params) do
    { code: "CUS-100", name: "顧客X", address: "北海道札幌市3-3-3",
      phone: "090-3333-3333", email: "x@example.com", point_balance: 999 }
  end
  let(:created_code) { "CUS-100" }
  let(:create_extra) do
    lambda {
      # ポイント残高はAPIから直接設定できない（参照のみ）
      expect(response_json).to eq({ "code" => "CUS-100", "name" => "顧客X",
                                    "address" => "北海道札幌市3-3-3",
                                    "phone" => "090-3333-3333",
                                    "email" => "x@example.com", "point_balance" => 0, "point_revocation_debt" => 0, "rank" => 1,
                                    "point_rate_percent" => 1,
                                    "cumulative_purchase_amount" => 0 })
    }
  end
  let(:duplicate_params) { { code: "CUS-001", name: "重複顧客" } }
  let(:invalid_create_params) { { code: "CUS-101" } }
  let(:invalid_create_errors) { [ "name: can't be blank" ] }
  let(:existing_code) { "CUS-001" }
  let(:existing_name) { "顧客A" }
  let(:show_path) { api_v1_customer_path("CUS-001") }
  let(:show_extra) do
    lambda {
      expect(response_json).to eq({ "code" => "CUS-001", "name" => "顧客A",
                                    "address" => "東京都千代田区1-1-1",
                                    "phone" => "090-0000-1001",
                                    "email" => "customer-a@example.com",
                                    "point_balance" => 91, "point_revocation_debt" => 0, "rank" => 1,
                                    "point_rate_percent" => 1,
                                    "cumulative_purchase_amount" => 0 })
    }
  end
  let(:unknown_show_path) { api_v1_customer_path("NOPE") }
  let(:unknown_show_errors) { [ "顧客コード NOPE の顧客が見つかりません" ] }
  let(:update_path) { api_v1_customer_path("CUS-001") }
  let(:update_params) do
    { code: "CHANGED", name: "顧客A改", address: "東京都港区4-4-4",
      phone: "090-4444-4444", email: "a2@example.com", point_balance: 0 }
  end
  let(:updated_name) { "顧客A改" }
  let(:update_extra) do
    lambda {
      expect(response_json["point_balance"]).to eq(91)
      expect(customers(:cus_one).reload.name).to eq("顧客A改")
      expect(customers(:cus_one).point_balance).to eq(91)
    }
  end
  let(:unknown_update_path) { api_v1_customer_path("NOPE") }
  let(:unknown_update_errors) { [ "顧客コード NOPE の顧客が見つかりません" ] }
  let(:deletable_delete_path) do
    api_v1_customer_path(Customer.create!(code: "CUS-200", name: "未使用顧客").code)
  end
  let(:deleted_code) { "CUS-200" }
  let(:conflict_delete_path) { api_v1_customer_path("CUS-001") }
  let(:conflict_errors) do
    [ "注文が存在する顧客は削除できません", "ポイント履歴が存在する顧客は削除できません" ]
  end
  let(:unknown_delete_path) { api_v1_customer_path("NOPE") }
  let(:unknown_delete_errors) { [ "顧客コード NOPE の顧客が見つかりません" ] }

  it_behaves_like "master api", "customers"
end
