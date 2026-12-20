# frozen_string_literal: true

class VehicleInspectionItemsController < ApplicationController
  include MasterCrud

  FORM_FIELDS = %i[name position active].freeze

  master_crud VehicleInspectionItem, permitted: FORM_FIELDS

  def index
    render_paginated_master_index(
      "vehicle_inspection_items/index", :vehicle_inspection_items,
      VehicleInspectionItem.search
    ) do |items|
      items.map { |item| serialize(item) }
    end
  end

  def new
    render inertia: "vehicle_inspection_items/new",
           props: { vehicle_inspection_item: { name: "", position: 0, active: true } }
  end

  def edit
    render inertia: "vehicle_inspection_items/edit",
           props: { vehicle_inspection_item: serialize(VehicleInspectionItem.find(params[:id])) }
  end

  private

  def serialize(item)
    { id: item.id, name: item.name, position: item.position, active: item.active }
  end
end
