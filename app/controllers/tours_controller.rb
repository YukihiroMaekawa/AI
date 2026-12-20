# frozen_string_literal: true

class ToursController < ApplicationController
  include MasterCrud

  master_crud Tour, permitted: %i[code name], immutable: %i[code]

  def index
    scope = Tour.search(**filter_params_for(Tour))
    render_paginated_master_index("tours/index", :tours, scope) do |tours|
      tours.map { |tour| serialize(tour) }
    end
  end

  def new
    render inertia: "tours/new", props: { tour: { code: "", name: "" } }
  end

  def edit
    render inertia: "tours/edit", props: { tour: serialize(Tour.find(params[:id])) }
  end

  private

  def serialize(tour)
    { id: tour.id, code: tour.code, name: tour.name }
  end
end
