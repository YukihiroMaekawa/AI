# frozen_string_literal: true

class TrucksController < ApplicationController
  include MasterCrud

  FORM_FIELDS = %i[
    vehicle_number registration_number vehicle_type capacity warehouse_id status inspection_due_on photo
  ].freeze

  wrap_parameters :truck, include: FORM_FIELDS, format: %i[json multipart_form]

  master_crud Truck, permitted: FORM_FIELDS, immutable: %i[vehicle_number]

  def index
    scope = Truck.search(**filter_params_for(Truck)).includes(:vehicle_terminals)
    render_paginated_master_index("trucks/index", :trucks, scope,
                                  extra_props: {
                                    warehouses: Warehouse.labeled_options,
                                    statuses: Truck.status_options,
                                    voice_calls_enabled: VoiceCalls::Configuration.enabled?
                                  }) do |trucks|
      mileage_totals = TruckMileageEntry.where(truck_id: trucks.map(&:id))
                                        .group(:truck_id).sum(:distance_km)
      trucks.map do |truck|
        serialize(truck).merge(cumulative_mileage_km: (mileage_totals[truck.id] || 0).to_f)
      end
    end
  end

  def voice_token
    return render json: { error: "Twilio通話は設定されていません" }, status: :service_unavailable unless
      VoiceCalls::Configuration.enabled?

    terminal = Truck.find(params[:id]).vehicle_terminals.first
    return render json: { error: "車両端末が登録されていません" }, status: :unprocessable_entity unless terminal

    response.headers["Cache-Control"] = "no-store"
    render json: {
      token: VoiceCalls::AccessToken.call(identity: "admin-#{current_user.id}"),
      identity: "terminal-#{terminal.id}"
    }
  end

  def new
    render inertia: "trucks/new", props: form_props(
      vehicle_number: "", registration_number: "", vehicle_type: "", capacity: "",
      warehouse_id: "", status: "active", inspection_due_on: "", photo: nil, photo_url: nil
    )
  end

  def edit
    render inertia: "trucks/edit", props: form_props(serialize(Truck.with_attached_photo.find(params[:id])))
  end

  private

  def form_props(truck)
    {
      truck: truck.merge(photo: nil),
      warehouses: Warehouse.labeled_options,
      statuses: Truck.status_options,
      photo_accept: Truck::PHOTO_CONTENT_TYPES.join(",")
    }
  end

  def master_params
    attributes = super
    attributes.delete(:photo) if attributes[:photo].blank?
    attributes
  end

  def serialize(truck)
    {
      id: truck.id,
      vehicle_terminal_id: truck.vehicle_terminals.first&.id,
      vehicle_number: truck.vehicle_number,
      registration_number: truck.registration_number,
      vehicle_type: truck.vehicle_type,
      capacity: truck.capacity,
      warehouse_id: truck.warehouse_id,
      warehouse_label: truck.warehouse.label,
      status: truck.status,
      status_label: truck.status_label,
      inspection_due_on: truck.inspection_due_on,
      photo_url: truck.photo_path
    }
  end
end
