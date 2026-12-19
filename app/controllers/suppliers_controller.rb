# frozen_string_literal: true

class SuppliersController < ApplicationController
  include MasterCrud

  master_crud Supplier,
              permitted: [ :code, :name, :address, :closing_day,
                           { payment_destinations_attributes: %i[id currency address _destroy] } ],
              immutable: %i[code]

  def index
    scope = Supplier.search(**filter_params_for(Supplier)).includes(:payment_destinations)
    render_paginated_master_index("suppliers/index", :suppliers, scope,
                                  extra_props: { payment_test_amount: Payments::PaymentTest::AMOUNT }) do |suppliers|
      suppliers.map { |supplier| serialize(supplier) }
    end
  end

  def network
    render json: { network: Payments::AddressFormat.network_for(params[:address])&.upcase }
  end

  def new
    render inertia: "suppliers/new", props: {
      supplier: { code: "", name: "", address: "", closing_day: Supplier::DEFAULT_CLOSING_DAY.to_s,
                  payment_destinations_attributes: [] },
      closing_day_options: Supplier.closing_day_options
    }
  end

  def edit
    supplier = Supplier.includes(:payment_destinations).find(params[:id])
    render inertia: "suppliers/edit", props: {
      supplier: serialize_form(supplier),
      closing_day_options: Supplier.closing_day_options
    }
  end

  private

  def serialize_form(supplier)
    serialize(supplier).except(:payment_destinations, :closing_day_label).merge(
      payment_destinations_attributes: supplier.payment_destinations.ordered.map do |destination|
        { id: destination.id, currency: destination.currency, address: destination.address }
      end
    )
  end

  def serialize(supplier)
    {
      id: supplier.id,
      code: supplier.code,
      name: supplier.name,
      address: supplier.address || "",
      closing_day: supplier.closing_day.to_s,
      closing_day_label: supplier.closing_day_label,
      payment_destinations: supplier.payment_destinations.ordered.map do |destination|
        { id: destination.id, currency: destination.currency,
          address: destination.address, network: destination.network.upcase,
          label: destination.label }
      end
    }
  end
end
