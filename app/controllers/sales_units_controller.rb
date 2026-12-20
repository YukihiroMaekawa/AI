# frozen_string_literal: true

class SalesUnitsController < ApplicationController
  include MasterCrud

  master_crud SalesUnit,
              permitted: %i[code name tour_id sale_method application_starts_at
                             application_ends_at draw_at payment_deadline_at price target_audience
                             seat_type_selection_enabled],
              immutable: %i[code]

  def index
    scope = SalesUnit.search(**filter_params_for(SalesUnit)).includes(:tour)
    render_paginated_master_index("sales_units/index", :sales_units, scope) do |sales_units|
      sales_units.map { |sales_unit| serialize(sales_unit) }
    end
  end

  def new
    render inertia: "sales_units/new", props: {
      sales_unit: {
        code: "", name: "", tour_id: "", sale_method: "lottery",
        application_starts_at: "", application_ends_at: "", draw_at: "",
        payment_deadline_at: "", price: "", target_audience: "",
        seat_type_selection_enabled: false
      },
      tours: Tour.labeled_options,
      sale_methods: SalesUnit.sale_method_options,
      seat_type_selection_options: SalesUnit.seat_type_selection_options
    }
  end

  def edit
    sales_unit = SalesUnit.includes(:tour).find(params[:id])
    render inertia: "sales_units/edit", props: {
      sales_unit: serialize(sales_unit),
      tours: Tour.labeled_options,
      sale_methods: SalesUnit.sale_method_options,
      seat_type_selection_options: SalesUnit.seat_type_selection_options
    }
  end

  private

  def serialize(sales_unit)
    {
      id: sales_unit.id,
      code: sales_unit.code,
      name: sales_unit.name,
      tour_id: sales_unit.tour_id,
      tour_label: sales_unit.tour.label,
      sale_method: sales_unit.sale_method,
      application_starts_at: sales_unit.application_starts_at&.in_time_zone&.strftime("%Y-%m-%dT%H:%M"),
      application_ends_at: sales_unit.application_ends_at&.in_time_zone&.strftime("%Y-%m-%dT%H:%M"),
      draw_at: sales_unit.draw_at&.in_time_zone&.strftime("%Y-%m-%dT%H:%M"),
      payment_deadline_at: sales_unit.payment_deadline_at&.in_time_zone&.strftime("%Y-%m-%dT%H:%M"),
      price: sales_unit.price,
      target_audience: sales_unit.target_audience,
      seat_type_selection_enabled: sales_unit.seat_type_selection_enabled,
      lottery_drawn_at: sales_unit.lottery_drawn_at
    }
  end
end
