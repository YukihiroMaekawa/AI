# frozen_string_literal: true

class SuppliersController < ApplicationController
  include MasterCrud

  master_crud Supplier, permitted: %i[code name address], immutable: %i[code]

  def index
    scope = Supplier.search(**filter_params_for(Supplier))
    render_paginated_master_index("suppliers/index", :suppliers, scope) do |suppliers|
      suppliers.map { |supplier| serialize(supplier) }
    end
  end

  def new
    render inertia: "suppliers/new", props: {
      supplier: { code: "", name: "", address: "" }
    }
  end

  def edit
    supplier = Supplier.find(params[:id])
    render inertia: "suppliers/edit", props: { supplier: serialize(supplier) }
  end

  private

  def serialize(supplier)
    {
      id: supplier.id,
      code: supplier.code,
      name: supplier.name,
      address: supplier.address || ""
    }
  end
end
