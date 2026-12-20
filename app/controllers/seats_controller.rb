# frozen_string_literal: true

class SeatsController < ApplicationController
  include MasterCrud

  master_crud Seat, permitted: %i[venue_id seat_type row_number seat_number]

  def index
    scope = Seat.search(**filter_params_for(Seat)).includes(:venue)
    render_paginated_master_index("seats/index", :seats, scope) do |seats|
      seats.map { |seat| serialize(seat) }
    end
  end

  def new
    render inertia: "seats/new", props: {
      seat: { venue_id: "", seat_type: "", row_number: "", seat_number: "" },
      venues: Venue.labeled_options
    }
  end

  def edit
    seat = Seat.includes(:venue).find(params[:id])
    render inertia: "seats/edit", props: {
      seat: serialize(seat).slice(:id, :venue_id, :seat_type, :row_number, :seat_number),
      venues: Venue.labeled_options
    }
  end

  private

  def serialize(seat)
    {
      id: seat.id,
      venue_id: seat.venue_id,
      venue_label: seat.venue.label,
      seat_type: seat.seat_type,
      row_number: seat.row_number,
      seat_number: seat.seat_number,
      code: seat.label,
      name: seat.venue.name
    }
  end
end
