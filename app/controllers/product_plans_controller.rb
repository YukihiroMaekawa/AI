# frozen_string_literal: true

# 商品企画マスター（販売期間を持つ企画。期間外の商品は注文登録不可）。
class ProductPlansController < ApplicationController
  include MasterCrud

  master_crud ProductPlan,
              permitted: %i[code name artist_id sales_unit_id sales_type ticket_issuance_method
                            sales_start_on sales_end_on],
              immutable: %i[code]

  def index
    scope = ProductPlan.search(**filter_params_for(ProductPlan)).includes(:artist, sales_unit: :tour)
    render_paginated_master_index("product_plans/index", :product_plans, scope) do |plans|
      plans.map { |plan| serialize(plan) }
    end
  end

  def new
    render inertia: "product_plans/new", props: {
      product_plan: { code: "", name: "", artist_id: "", sales_unit_id: "",
                      sales_type: "standard",
                      ticket_issuance_method: "", sales_start_on: "", sales_end_on: "" },
      artists: Artist.labeled_options,
      sales_units: sales_unit_options,
      sales_types: ProductPlan.sales_type_options,
      ticket_issuance_methods: ProductPlan.ticket_issuance_method_options
    }
  end

  def edit
    plan = ProductPlan.find(params[:id])
    render inertia: "product_plans/edit", props: {
      product_plan: serialize(plan),
      artists: Artist.labeled_options,
      sales_units: sales_unit_options,
      sales_types: ProductPlan.sales_type_options,
      ticket_issuance_methods: ProductPlan.ticket_issuance_method_options
    }
  end

  private

  def serialize(plan)
    {
      id: plan.id,
      code: plan.code,
      name: plan.name,
      sales_unit_id: plan.sales_unit_id || "",
      sales_unit_label: plan.sales_unit&.label,
      artist_id: plan.artist_id || "",
      artist_label: plan.artist&.label,
      sales_type: plan.sales_type,
      sales_type_label: ProductPlan::SALES_TYPES.fetch(plan.sales_type),
      ticket_issuance_method: plan.ticket_issuance_method || "",
      ticket_issuance_method_label: ProductPlan::TICKET_ISSUANCE_METHODS[plan.ticket_issuance_method],
      sales_start_on: plan.sales_start_on&.iso8601 || "",
      sales_end_on: plan.sales_end_on&.iso8601 || "",
      sales_period_label: plan.sales_period_label,
      sellable: plan.sellable_on?
    }
  end

  def sales_unit_options
    SalesUnit.includes(:tour).ordered.map do |sales_unit|
      { id: sales_unit.id, label: sales_unit.label,
        product_plan_code: sales_unit.product_plan_code }
    end
  end
end
