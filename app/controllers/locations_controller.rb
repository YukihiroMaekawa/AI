# frozen_string_literal: true

class LocationsController < ApplicationController
  def index
    locations = Location.ordered.with_shelves_count.includes(:warehouse)
    render inertia: "locations/index", props: {
      locations: locations.map { |loc|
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

  def create
    location = Location.new(location_params)
    if location.save
      redirect_to locations_path
    else
      redirect_with_errors(new_location_path, location)
    end
  end

  def edit
    location = Location.find(params[:id])
    render inertia: "locations/edit", props: {
      location: { id: location.id, code: location.code, name: location.name,
                  warehouse_id: location.warehouse_id, priority: location.priority },
      warehouses: Warehouse.labeled_options
    }
  end

  def update
    location = Location.find(params[:id])
    if location.update(location_params.except(:code))
      redirect_to locations_path
    else
      redirect_with_errors(edit_location_path(location), location)
    end
  end

  def destroy
    destroy_and_redirect(Location.find(params[:id]), locations_path)
  end

  private

  def location_params
    params.require(:location).permit(:code, :name, :warehouse_id, :priority)
  end
end
