# frozen_string_literal: true

class ReturnReasonsController < ApplicationController
  def index
    scope = ReturnReason.search(code: params[:code], name: params[:name])
    reasons, pagination = paginate(scope)

    render inertia: "return_reasons/index", props: {
      return_reasons: reasons.map { |reason| serialize(reason) },
      pagination: pagination,
      filters: { code: params[:code] || "", name: params[:name] || "" }
    }
  end

  def new
    render inertia: "return_reasons/new", props: {
      return_reason: { code: "", name: "" }
    }
  end

  def create
    reason = ReturnReason.new(reason_params)
    if reason.save
      redirect_to return_reasons_path
    else
      redirect_with_errors(new_return_reason_path, reason)
    end
  end

  def edit
    reason = ReturnReason.find(params[:id])
    render inertia: "return_reasons/edit", props: { return_reason: serialize(reason) }
  end

  def update
    reason = ReturnReason.find(params[:id])
    if reason.update(reason_params.except(:code))
      redirect_to return_reasons_path
    else
      redirect_with_errors(edit_return_reason_path(reason), reason)
    end
  end

  def destroy
    destroy_and_redirect(ReturnReason.find(params[:id]), return_reasons_path)
  end

  private

  def reason_params
    params.require(:return_reason).permit(:code, :name)
  end

  def serialize(reason)
    {
      id: reason.id,
      code: reason.code,
      name: reason.name
    }
  end
end
