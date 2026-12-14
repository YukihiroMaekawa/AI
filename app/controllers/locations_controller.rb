# frozen_string_literal: true

class LocationsController < ApplicationController
  include MasterCrud

  master_crud Location, permitted: %i[code name warehouse_id priority], immutable: %i[code]

  def index
    page_locations, pagination = paginate(Location.ordered.with_shelves_count.includes(:warehouse))
    render inertia: "locations/index", props: {
      pagination: pagination,
      locations: page_locations.map { |loc|
        { id: loc.id, code: loc.code, name: loc.name, priority: loc.priority,
          shelves_count: loc.shelves_count,
          warehouse_label: loc.warehouse.label }
      }
    }
  end

  def new
    render inertia: "locations/new", props: {
      location: { code: "", name: "", warehouse_id: "", priority: Location::DEFAULT_PRIORITY },
      warehouses: Warehouse.labeled_options
    }
  end

  def edit
    location = Location.find(params[:id])
    render inertia: "locations/edit", props: {
      location: { id: location.id, code: location.code, name: location.name,
                  warehouse_id: location.warehouse_id, priority: location.priority },
      warehouses: Warehouse.labeled_options
    }
  end
end
