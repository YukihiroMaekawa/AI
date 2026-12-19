# frozen_string_literal: true

class WarehousesController < ApplicationController
  include MasterCrud

  master_crud Warehouse, permitted: [ :code, :name, { area_ids: [] } ], immutable: %i[code]

  def index
    page_warehouses, pagination = paginate(Warehouse.ordered.with_locations_count.includes(:areas))
    render inertia: "warehouses/index", props: {
      pagination: pagination,
      warehouses: page_warehouses.map { |wh|
        { id: wh.id, code: wh.code, name: wh.name, locations_count: wh.locations_count,
          area_names: wh.areas.map(&:name) }
      }
    }
  end

  def new
    render inertia: "warehouses/new", props: {
      warehouse: { code: "", name: "", area_ids: [] },
      areas: Area.labeled_options
    }
  end

  def edit
    warehouse = Warehouse.find(params[:id])
    render inertia: "warehouses/edit", props: {
      warehouse: { id: warehouse.id, code: warehouse.code, name: warehouse.name,
                   area_ids: warehouse.area_ids.map(&:to_s) },
      areas: Area.labeled_options
    }
  end

  private

  # Rails does not wrap top-level JSON array attributes in the resource key.
  def master_params
    super.merge(params.permit(area_ids: []))
  end
end
