# frozen_string_literal: true

class ArtistsController < ApplicationController
  include MasterCrud

  master_crud Artist, permitted: %i[code name], immutable: %i[code]

  def index
    scope = Artist.search(**filter_params_for(Artist))
    render_paginated_master_index("artists/index", :artists, scope) do |artists|
      artists.map { |artist| serialize(artist) }
    end
  end

  def new
    render inertia: "artists/new", props: { artist: { code: "", name: "" } }
  end

  def edit
    render inertia: "artists/edit", props: { artist: serialize(Artist.find(params[:id])) }
  end

  private

  def serialize(artist)
    { id: artist.id, code: artist.code, name: artist.name }
  end
end
