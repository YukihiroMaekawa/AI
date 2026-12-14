# frozen_string_literal: true

class WarehousesController < ApplicationController
  include MasterCrud

  master_crud Warehouse, permitted: %i[code name], immutable: %i[code]

  def index
    page_warehouses, pagination = paginate(Warehouse.ordered.with_locations_count)
    render inertia: "warehouses/index", props: {
      pagination: pagination,
      warehouses: page_warehouses.map { |wh|
        { id: wh.id, code: wh.code, name: wh.name, locations_count: wh.locations_count }
      }
    }
  end

  def new
    render inertia: "warehouses/new", props: { warehouse: { code: "", name: "" } }
  end

  def edit
    warehouse = Warehouse.find(params[:id])
    render inertia: "warehouses/edit", props: { warehouse: { id: warehouse.id, code: warehouse.code, name: warehouse.name } }
  end
end
