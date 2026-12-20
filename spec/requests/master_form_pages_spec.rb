# frozen_string_literal: true

require "rails_helper"

# マスター系8種（倉庫・仕入先・顧客・商品・ロケーション・棚・廃棄理由・返品理由）の
# index / new / edit GET を一括検証する。各コントローラの render inertia の
# コンポーネント名と props の形（<resource>/index 等、一覧は複数形キー、
# フォームは単数形キーにレコードのハッシュ）を固定する。
RSpec.describe "Master form pages" do
  # record / expected_props は fixture を引くため、例の中で instance_exec する
  # ラムダで渡す（describe 本体では fixture メソッドが使えない）
  shared_examples "master form pages" do |resource:, index_path:, new_path:, edit_path:,
                                           list_prop:, record_prop:, record:, expected_code:,
                                           expected_props:, form_props: []|
    it "index renders #{resource}/index with the record in the list props" do
      get public_send(index_path)

      expect(response).to have_http_status(:success)
      expect(inertia_component).to eq("#{resource}/index")
      expect(inertia_prop_values(list_prop, "code")).to include(expected_code)
    end

    it "new renders #{resource}/new with a blank record props" do
      get public_send(new_path)

      expect(response).to have_http_status(:success)
      expect(inertia_component).to eq("#{resource}/new")
      expect(inertia_props.fetch(record_prop)).to include("code" => "")
      expect(inertia_props.fetch(record_prop)).not_to have_key("id")
      expect(inertia_props.keys).to include(*form_props) if form_props.any?
    end

    it "edit renders #{resource}/edit with the record props" do
      target = instance_exec(&record)
      get public_send(edit_path, target)

      expect(response).to have_http_status(:success)
      expect(inertia_component).to eq("#{resource}/edit")
      expect(inertia_props.fetch(record_prop)).to include("id" => target.id)
      expect(inertia_props.fetch(record_prop))
        .to include(instance_exec(target, &expected_props))
      expect(inertia_props.keys).to include(*form_props) if form_props.any?
    end
  end

  describe "warehouses" do
    it_behaves_like "master form pages",
                    resource: "warehouses",
                    index_path: :warehouses_path,
                    new_path: :new_warehouse_path,
                    edit_path: :edit_warehouse_path,
                    list_prop: "warehouses",
                    record_prop: "warehouse",
                    record: -> { warehouses(:main) },
                    expected_code: "MAIN",
                    expected_props: ->(_rec) { { "code" => "MAIN", "name" => "メイン倉庫" } }

    it "index list props include each warehouse with its locations count" do
      get warehouses_path

      row = inertia_props.fetch("warehouses").find { |wh| wh["code"] == "MAIN" }
      expect(row).to include(
        "id" => warehouses(:main).id, "name" => "メイン倉庫", "locations_count" => 2
      )
      expect(inertia_prop_values("warehouses", "code")).to include("SUB")
    end
  end

  describe "suppliers" do
    it_behaves_like "master form pages",
                    resource: "suppliers",
                    index_path: :suppliers_path,
                    new_path: :new_supplier_path,
                    edit_path: :edit_supplier_path,
                    list_prop: "suppliers",
                    record_prop: "supplier",
                    record: -> { suppliers(:sup_one) },
                    expected_code: "SUP-001",
                    expected_props: lambda { |_rec|
                      { "code" => "SUP-001", "name" => "仕入先A",
                        "address" => "東京都千代田区1-1-1", "closing_day" => "31" }
                    },
                    form_props: %w[closing_day_options]
  end

  describe "customers" do
    it_behaves_like "master form pages",
                    resource: "customers",
                    index_path: :customers_path,
                    new_path: :new_customer_path,
                    edit_path: :edit_customer_path,
                    list_prop: "customers",
                    record_prop: "customer",
                    record: -> { customers(:cus_one) },
                    expected_code: "CUS-001",
                    expected_props: lambda { |_rec|
                      { "code" => "CUS-001", "name" => "顧客A",
                        "address" => "東京都千代田区1-1-1", "point_balance" => 91 }
                    }
  end

  describe "artists" do
    it_behaves_like "master form pages",
                    resource: "artists",
                    index_path: :artists_path,
                    new_path: :new_artist_path,
                    edit_path: :edit_artist_path,
                    list_prop: "artists",
                    record_prop: "artist",
                    record: -> { artists(:tour_artist) },
                    expected_code: "ART-001",
                    expected_props: ->(_rec) {
                      { "code" => "ART-001", "name" => "サンプルバンド" }
                    }
  end

  describe "venues" do
    it_behaves_like "master form pages",
                    resource: "venues",
                    index_path: :venues_path,
                    new_path: :new_venue_path,
                    edit_path: :edit_venue_path,
                    list_prop: "venues",
                    record_prop: "venue",
                    record: -> { venues(:tokyo_dome) },
                    expected_code: "VEN-001",
                    expected_props: ->(_rec) {
                      { "code" => "VEN-001", "name" => "東京ドーム" }
                    }
  end

  describe "product_plans" do
    before do
      ProductPlan.find_or_create_by!(code: "PLAN-MASTER") { |plan| plan.name = "ツアー" }
    end

    it_behaves_like "master form pages",
                    resource: "product_plans",
                    index_path: :product_plans_path,
                    new_path: :new_product_plan_path,
                    edit_path: :edit_product_plan_path,
                    list_prop: "product_plans",
                    record_prop: "product_plan",
                    record: -> { ProductPlan.find_by!(code: "PLAN-MASTER") },
                    expected_code: "PLAN-MASTER",
                    expected_props: ->(_rec) { { "code" => "PLAN-MASTER", "name" => "ツアー" } },
                    form_props: %w[artists sales_units sales_types ticket_issuance_methods]
  end

  describe "products" do
    it_behaves_like "master form pages",
                    resource: "products",
                    index_path: :products_path,
                    new_path: :new_product_path,
                    edit_path: :edit_product_path,
                    list_prop: "products",
                    record_prop: "product",
                    record: -> { products(:one) },
                    expected_code: "SKU-001",
                    expected_props: lambda { |_rec|
                      { "code" => "SKU-001", "name" => "商品A", "product_plan_id" => "" }
                    },
                    form_props: %w[
                      blank_variant packing_types packaging_sizes tax_rates suppliers product_plans venues
                      image_accept box_capacity
                    ]
  end

  describe "locations" do
    it_behaves_like "master form pages",
                    resource: "locations",
                    index_path: :locations_path,
                    new_path: :new_location_path,
                    edit_path: :edit_location_path,
                    list_prop: "locations",
                    record_prop: "location",
                    record: -> { locations(:a001) },
                    expected_code: "A001",
                    expected_props: lambda { |_rec|
                      { "code" => "A001", "name" => "第1倉庫",
                        "warehouse_id" => warehouses(:main).id }
                    },
                    form_props: %w[warehouses]
  end

  describe "shelves" do
    it_behaves_like "master form pages",
                    resource: "shelves",
                    index_path: :shelves_path,
                    new_path: :new_shelf_path,
                    edit_path: :edit_shelf_path,
                    list_prop: "shelves",
                    record_prop: "shelf",
                    record: -> { shelves(:a001_001) },
                    expected_code: "001",
                    expected_props: lambda { |_rec|
                      { "code" => "001", "name" => "上段",
                        "location_id" => locations(:a001).id,
                        "location_label" => "A001 第1倉庫" }
                    },
                    form_props: %w[locations]
  end

  describe "disposal_reasons" do
    it_behaves_like "master form pages",
                    resource: "disposal_reasons",
                    index_path: :disposal_reasons_path,
                    new_path: :new_disposal_reason_path,
                    edit_path: :edit_disposal_reason_path,
                    list_prop: "disposal_reasons",
                    record_prop: "disposal_reason",
                    record: -> { disposal_reasons(:expired) },
                    expected_code: "expired",
                    expected_props: ->(_rec) { { "code" => "expired", "name" => "期限切れ" } }
  end

  describe "return_reasons" do
    it_behaves_like "master form pages",
                    resource: "return_reasons",
                    index_path: :return_reasons_path,
                    new_path: :new_return_reason_path,
                    edit_path: :edit_return_reason_path,
                    list_prop: "return_reasons",
                    record_prop: "return_reason",
                    record: -> { return_reasons(:defective) },
                    expected_code: "defective",
                    expected_props: ->(_rec) { { "code" => "defective", "name" => "不良品" } }
  end
end
