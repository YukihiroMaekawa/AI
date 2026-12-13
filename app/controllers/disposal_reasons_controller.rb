# frozen_string_literal: true

class DisposalReasonsController < ApplicationController
  include MasterCrud

  master_crud DisposalReason, permitted: %i[code name], immutable: %i[code]

  def index
    scope = DisposalReason.search(**filter_params_for(DisposalReason))
    render_paginated_master_index("disposal_reasons/index", :disposal_reasons, scope) do |reasons|
      reasons.map { |reason| serialize(reason) }
    end
  end

  def new
    render inertia: "disposal_reasons/new", props: {
      disposal_reason: { code: "", name: "" }
    }
  end

  def edit
    reason = DisposalReason.find(params[:id])
    render inertia: "disposal_reasons/edit", props: { disposal_reason: serialize(reason) }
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
