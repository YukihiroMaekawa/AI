# frozen_string_literal: true

class DisposalReasonsController < ApplicationController
  def index
    scope = DisposalReason.search(code: params[:code], name: params[:name])
    reasons, pagination = paginate(scope)

    render inertia: "disposal_reasons/index", props: {
      disposal_reasons: reasons.map { |reason| serialize(reason) },
      pagination: pagination,
      filters: { code: params[:code] || "", name: params[:name] || "" }
    }
  end

  def new
    render inertia: "disposal_reasons/new", props: {
      disposal_reason: { code: "", name: "" }
    }
  end

  def create
    reason = DisposalReason.new(reason_params)
    if reason.save
      redirect_to disposal_reasons_path
    else
      redirect_with_errors(new_disposal_reason_path, reason)
    end
  end

  def edit
    reason = DisposalReason.find(params[:id])
    render inertia: "disposal_reasons/edit", props: { disposal_reason: serialize(reason) }
  end

  def update
    reason = DisposalReason.find(params[:id])
    if reason.update(reason_params.except(:code))
      redirect_to disposal_reasons_path
    else
      redirect_with_errors(edit_disposal_reason_path(reason), reason)
    end
  end

  def destroy
    destroy_and_redirect(DisposalReason.find(params[:id]), disposal_reasons_path)
  end

  private

  def reason_params
    params.require(:disposal_reason).permit(:code, :name)
  end

  def serialize(reason)
    {
      id: reason.id,
      code: reason.code,
      name: reason.name
    }
  end
end
