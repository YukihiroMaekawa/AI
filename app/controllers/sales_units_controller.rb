# frozen_string_literal: true

class SalesUnitsController < ApplicationController
  include MasterCrud

  master_crud SalesUnit, permitted: %i[code name tour_id], immutable: %i[code tour_id]

  def index
    scope = SalesUnit.search(**filter_params_for(SalesUnit)).includes(:tour)
    render_paginated_master_index("sales_units/index", :sales_units, scope) do |sales_units|
      sales_units.map { |sales_unit| serialize(sales_unit) }
    end
  end

  def new
    render inertia: "sales_units/new", props: {
      sales_unit: { code: "", name: "", tour_id: "" },
      tours: Tour.labeled_options
    }
  end

  def edit
    render inertia: "sales_units/edit", props: {
      sales_unit: serialize(SalesUnit.includes(:tour).find(params[:id])),
      tours: Tour.labeled_options
    }
  end

  private

  def serialize(sales_unit)
    {
      id: sales_unit.id,
      code: sales_unit.code,
      name: sales_unit.name,
      tour_id: sales_unit.tour_id,
      tour_label: sales_unit.tour.label
    }
  end
end
