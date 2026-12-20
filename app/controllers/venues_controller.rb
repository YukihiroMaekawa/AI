# frozen_string_literal: true

class VenuesController < ApplicationController
  include MasterCrud

  master_crud Venue, permitted: %i[code name], immutable: %i[code]

  def index
    scope = Venue.search(**filter_params_for(Venue))
    render_paginated_master_index("venues/index", :venues, scope) do |venues|
      venues.map { |venue| serialize(venue) }
    end
  end

  def new
    render inertia: "venues/new", props: { venue: { code: "", name: "" } }
  end

  def edit
    render inertia: "venues/edit", props: { venue: serialize(Venue.find(params[:id])) }
  end

  private

  def serialize(venue)
    { id: venue.id, code: venue.code, name: venue.name }
  end
end
