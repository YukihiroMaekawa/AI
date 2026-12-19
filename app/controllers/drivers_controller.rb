# frozen_string_literal: true

class DriversController < ApplicationController
  include MasterCrud

  FORM_FIELDS = %i[driver_code name phone].freeze

  master_crud Driver, permitted: FORM_FIELDS, immutable: %i[driver_code]

  def index
    render_paginated_master_index("drivers/index", :drivers, Driver.search) do |drivers|
      drivers.map { |driver| serialize(driver) }
    end
  end

  def new
    render inertia: "drivers/new", props: { driver: { driver_code: "", name: "", phone: "" } }
  end

  def edit
    render inertia: "drivers/edit", props: { driver: serialize(Driver.find(params[:id])) }
  end

  private

  def serialize(driver)
    { id: driver.id, driver_code: driver.driver_code, name: driver.name, phone: driver.phone }
  end
end
