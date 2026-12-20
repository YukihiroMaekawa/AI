# frozen_string_literal: true

class PerformancesController < ApplicationController
  include MasterCrud

  master_crud Performance, permitted: %i[tour_id venue_id code starts_at ticket_capacity]

  def index
    performances = Performance.includes(:tour, :venue).ordered
    page_performances, pagination = paginate(performances)
    render inertia: "performances/index", props: {
      performances: page_performances.map { |performance| serialize(performance) },
      pagination: pagination
    }
  end

  def new
    render inertia: "performances/new", props: {
      performance: { tour_id: "", venue_id: "", code: "", starts_at: "", ticket_capacity: "" },
      **form_options
    }
  end

  def edit
    performance = Performance.includes(:tour, :venue).find(params[:id])
    render inertia: "performances/edit",
           props: { performance: serialize(performance), **form_options }
  end

  private

  def serialize(performance)
    {
      id: performance.id,
      code: performance.code,
      tour_id: performance.tour_id,
      tour_label: performance.tour.label,
      venue_id: performance.venue_id,
      venue_label: performance.venue.label,
      starts_at: performance.starts_at.in_time_zone.strftime("%Y-%m-%dT%H:%M"),
      starts_at_label: performance.starts_at.in_time_zone.strftime("%Y-%m-%d %H:%M"),
      ticket_capacity: performance.ticket_capacity
    }
  end

  def form_options
    { tours: Tour.labeled_options, venues: Venue.labeled_options }
  end
end
