# frozen_string_literal: true

class LocationsController < InertiaController
  def index
    locations = Location.order(:code).left_joins(:shelves)
                  .select("locations.*, COUNT(shelves.id) AS shelves_count")
                  .group("locations.id")
    render inertia: {
      locations: locations.map { |loc|
        { id: loc.id, code: loc.code, name: loc.name, shelves_count: loc.shelves_count }
      }
    }
  end

  def new
    render inertia: { location: { code: "", name: "" } }
  end

  def create
    location = Location.new(location_params)
    if location.save
      redirect_to locations_path
    else
      redirect_to new_location_path, inertia: { errors: location.errors.to_hash(true) }
    end
  end

  def edit
    location = Location.find(params[:id])
    render inertia: { location: { id: location.id, code: location.code, name: location.name } }
  end

  def update
    location = Location.find(params[:id])
    if location.update(location_params.except(:code))
      redirect_to locations_path
    else
      redirect_to edit_location_path(location), inertia: { errors: location.errors.to_hash(true) }
    end
  end

  def destroy
    location = Location.find(params[:id])
    if location.shelves.exists?
      redirect_to locations_path, inertia: { errors: { base: "棚が存在するロケーションは削除できません" } }
    else
      location.destroy!
      redirect_to locations_path
    end
  end

  private

  def location_params
    params.require(:location).permit(:code, :name)
  end
end
