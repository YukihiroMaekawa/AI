# frozen_string_literal: true

class ShelvesController < InertiaController
  def index
    scope = Shelf.includes(:location).joins(:location)
              .order("locations.code", :code)
    scope = scope.where(location_id: params[:location_id]) if params[:location_id].present?
    render inertia: {
      shelves: scope.map { |shelf| serialize(shelf) },
      locations: Location.order(:code).map { |loc| { id: loc.id, label: loc.label } },
      filters: { location_id: params[:location_id] || "" }
    }
  end

  def new
    render inertia: {
      shelf: { location_id: "", code: "", name: "" },
      locations: Location.order(:code).map { |loc| { id: loc.id, label: loc.label } }
    }
  end

  def create
    shelf = Shelf.new(shelf_params)
    if shelf.save
      redirect_to shelves_path
    else
      redirect_to new_shelf_path, inertia: { errors: shelf.errors.to_hash(true) }
    end
  end

  def edit
    shelf = Shelf.find(params[:id])
    render inertia: {
      shelf: serialize(shelf),
      locations: Location.order(:code).map { |loc| { id: loc.id, label: loc.label } }
    }
  end

  def update
    shelf = Shelf.find(params[:id])
    if shelf.update(shelf_params.except(:code, :location_id))
      redirect_to shelves_path
    else
      redirect_to edit_shelf_path(shelf), inertia: { errors: shelf.errors.to_hash(true) }
    end
  end

  def destroy
    shelf = Shelf.find(params[:id])
    if defined?(Stock) && Stock.exists?(shelf_id: shelf.id)
      redirect_to shelves_path, inertia: { errors: { base: "在庫が存在する棚は削除できません" } }
    else
      shelf.destroy!
      redirect_to shelves_path
    end
  end

  private

  def shelf_params
    params.require(:shelf).permit(:location_id, :code, :name)
  end

  def serialize(shelf)
    {
      id: shelf.id,
      location_id: shelf.location_id,
      location_label: shelf.location.label,
      code: shelf.code,
      name: shelf.name || ""
    }
  end
end
