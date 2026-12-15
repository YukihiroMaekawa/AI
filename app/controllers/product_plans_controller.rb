# frozen_string_literal: true

# 商品企画マスター（販売期間を持つ企画。期間外の商品は注文登録不可）。
class ProductPlansController < ApplicationController
  include MasterCrud

  master_crud ProductPlan,
              permitted: %i[code name sales_start_on sales_end_on],
              immutable: %i[code]

  def index
    scope = ProductPlan.search(**filter_params_for(ProductPlan))
    render_paginated_master_index("product_plans/index", :product_plans, scope) do |plans|
      plans.map { |plan| serialize(plan) }
    end
  end

  def new
    render inertia: "product_plans/new", props: {
      product_plan: { code: "", name: "", sales_start_on: "", sales_end_on: "" }
    }
  end

  def edit
    plan = ProductPlan.find(params[:id])
    render inertia: "product_plans/edit", props: { product_plan: serialize(plan) }
  end

  private

  def serialize(plan)
    {
      id: plan.id,
      code: plan.code,
      name: plan.name,
      sales_start_on: plan.sales_start_on&.iso8601 || "",
      sales_end_on: plan.sales_end_on&.iso8601 || "",
      sales_period_label: plan.sales_period_label,
      sellable: plan.sellable_on?
    }
  end
end
