# frozen_string_literal: true

class ShelvesController < ApplicationController
  include MasterCrud

  master_crud Shelf, permitted: %i[location_id code name], immutable: %i[code location_id]

  def index
    scope = Shelf.ordered.in_location(params[:location_id])
    render inertia: "shelves/index", props: {
      shelves: scope.map { |shelf| serialize(shelf) },
      locations: Location.labeled_options,
      filters: { location_id: params[:location_id] || "" }
    }
  end

  def new
    render inertia: "shelves/new", props: {
      shelf: { location_id: "", code: "", name: "" },
      locations: Location.labeled_options
    }
  end

  def edit
    shelf = Shelf.find(params[:id])
    render inertia: "shelves/edit", props: {
      shelf: serialize(shelf),
      locations: Location.labeled_options
    }
  end

  private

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
