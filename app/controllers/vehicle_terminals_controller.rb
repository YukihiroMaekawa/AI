# frozen_string_literal: true

class VehicleTerminalsController < ApplicationController
  include MasterCrud

  FORM_FIELDS = %i[terminal_code truck_id password].freeze

  wrap_parameters include: FORM_FIELDS

  master_crud VehicleTerminal, permitted: FORM_FIELDS, immutable: %i[terminal_code]

  def index
    render_paginated_master_index("vehicle_terminals/index", :vehicle_terminals,
                                  VehicleTerminal.search) do |terminals|
      terminals.map { |terminal| serialize(terminal) }
    end
  end

  def new
    render inertia: "vehicle_terminals/new", props: form_props(
      { terminal_code: "", truck_id: "", password: "" }
    )
  end

  def edit
    terminal = VehicleTerminal.find(params[:id])
    render inertia: "vehicle_terminals/edit", props: form_props(
      serialize(terminal).merge(password: "")
    )
  end

  private

  def master_params
    attributes = super
    attributes.delete(:password) if attributes[:password].blank?
    attributes
  end

  def form_props(terminal)
    { vehicle_terminal: terminal,
      trucks: Truck.ordered.map { |truck| { id: truck.id, label: truck.label } } }
  end

  def serialize(terminal)
    {
      id: terminal.id,
      terminal_code: terminal.terminal_code,
      truck_id: terminal.truck_id.to_s,
      truck_label: terminal.truck.label
    }
  end
end
