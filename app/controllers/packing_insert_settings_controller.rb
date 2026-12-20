# frozen_string_literal: true

# 同梱物設定の一覧・登録・更新・削除。
class PackingInsertSettingsController < ApplicationController
  include MasterCrud

  FORM_FIELDS = [
    :target_type, :product_id, :product_plan_id, :customer_id, :starts_on, :ends_on,
    { items_attributes: %i[id product_registry_id quantity _destroy] }
  ].freeze

  WRAP_FIELDS = %i[target_type product_id product_plan_id customer_id starts_on ends_on items_attributes].freeze

  wrap_parameters :packing_insert_setting, include: WRAP_FIELDS, format: %i[json]

  master_crud PackingInsertSetting, permitted: FORM_FIELDS

  def index
    scope = PackingInsertSetting.includes(
      :product, :product_plan, :customer,
      items: { product_registry: { product_variant: :product } }
    ).ordered
    settings, pagination = paginate(scope)
    render inertia: "packing_insert_settings/index", props: {
      packing_insert_settings: settings.map { |setting| serialize(setting) },
      pagination: pagination
    }
  end

  def new
    setting = PackingInsertSetting.new(target_type: "all_orders")
    setting.items.build(quantity: 1)
    render inertia: "packing_insert_settings/new", props: form_props(setting)
  end

  def edit
    setting = PackingInsertSetting.includes(
      items: { product_registry: { product_variant: :product } }
    ).find(params[:id])
    render inertia: "packing_insert_settings/edit", props: form_props(setting)
  end

  private

  def form_props(setting)
    {
      packing_insert_setting: {
        id: setting.id,
        target_type: setting.target_type,
        product_id: setting.product_id || "",
        product_plan_id: setting.product_plan_id || "",
        customer_id: setting.customer_id || "",
        starts_on: setting.starts_on&.iso8601 || "",
        ends_on: setting.ends_on&.iso8601 || "",
        items_attributes: setting.items.map do |item|
          { id: item.id, product_registry_id: item.product_registry_id || "",
            quantity: item.quantity || 1, _destroy: false }
        end
      },
      target_types: PackingInsertSetting::TARGET_TYPES.map { |value, label| { value: value, label: label } },
      products: Product.ordered.map { |product| { id: product.id, label: product.label } },
      product_plans: ProductPlan.ordered.map { |plan| { id: plan.id, label: plan.label } },
      customers: Customer.ordered.map { |customer| { id: customer.id, label: customer.label } },
      insert_items: ProductVariant.joins(:product_registry)
                                  .includes(:product, :product_registry)
                                  .where(product_registries: { insert_item: true, artist_ticket: false })
                                  .ordered.map do |variant|
        { id: variant.product_registry.id, label: variant.sku_label }
      end
    }
  end

  def serialize(setting)
    target = setting.product || setting.product_plan || setting.customer
    {
      id: setting.id,
      target_label: setting.target_label,
      target_name: target&.label || "すべて",
      starts_on: setting.starts_on&.iso8601,
      ends_on: setting.ends_on&.iso8601,
      items: setting.items.map do |item|
        variant = item.product_registry.product_variant
        { label: variant.sku_label, quantity: item.quantity }
      end
    }
  end
end
