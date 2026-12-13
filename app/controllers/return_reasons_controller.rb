# frozen_string_literal: true

class ReturnReasonsController < ApplicationController
  include MasterCrud

  master_crud ReturnReason, permitted: %i[code name], immutable: %i[code]

  def index
    scope = ReturnReason.search(**filter_params_for(ReturnReason))
    render_paginated_master_index("return_reasons/index", :return_reasons, scope) do |reasons|
      reasons.map { |reason| serialize(reason) }
    end
  end

  def new
    render inertia: "return_reasons/new", props: {
      return_reason: { code: "", name: "" }
    }
  end

  def edit
    reason = ReturnReason.find(params[:id])
    render inertia: "return_reasons/edit", props: { return_reason: serialize(reason) }
  end

  private

  def serialize(reason)
    {
      id: reason.id,
      code: reason.code,
      name: reason.name
    }
  end
end
