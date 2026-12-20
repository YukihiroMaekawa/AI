# frozen_string_literal: true

require "rails_helper"

RSpec.describe "Packing insert settings CRUD" do
  it "creates, displays, updates, and deletes a setting with multiple inserts" do
    first_insert = create_product(code: "SETTING-INSERT-1", insert_item: true)
    second_insert = create_product(code: "SETTING-INSERT-2", insert_item: true)
    plan = ProductPlan.create!(code: "SETTING-PLAN", name: "冬企画")
    product = create_product(code: "SETTING-PRODUCT", product_plan: plan)

    expect {
      post packing_insert_settings_path, params: {
        packing_insert_setting: {
          target_type: "product",
          product_id: product.product_id,
          starts_on: "2026-12-01",
          ends_on: "2026-12-31",
          items_attributes: [
            { product_registry_id: first_insert.product_registry.id, quantity: 1 },
            { product_registry_id: second_insert.product_registry.id, quantity: 2 }
          ]
        }
      }
    }.to change(PackingInsertSetting, :count).by(1)
    setting = PackingInsertSetting.last
    expect(response).to redirect_to(packing_insert_settings_path)
    expect(setting.items.map(&:quantity)).to contain_exactly(1, 2)

    get packing_insert_settings_path
    expect(response).to have_http_status(:success)
    expect(response.body).to include("SETTING-PRODUCT", "2026-12-01")

    patch packing_insert_setting_path(setting), params: {
      packing_insert_setting: {
        target_type: "product_plan",
        product_id: "",
        product_plan_id: plan.id,
        customer_id: "",
        starts_on: "2026-12-01",
        ends_on: "2026-12-31",
        items_attributes: [
          { id: setting.items.first.id, product_registry_id: first_insert.product_registry.id,
            quantity: 3 },
          { id: setting.items.second.id, product_registry_id: second_insert.product_registry.id,
            quantity: 2 }
        ]
      }
    }
    expect(response).to redirect_to(packing_insert_settings_path)
    expect(setting.reload.target_type).to eq("product_plan")
    expect(setting.items.find_by!(product_registry: first_insert.product_registry).quantity).to eq(3)

    expect {
      delete packing_insert_setting_path(setting)
    }.to change(PackingInsertSetting, :count).by(-1)
  end
end
