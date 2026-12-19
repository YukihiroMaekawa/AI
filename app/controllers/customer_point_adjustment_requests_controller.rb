# frozen_string_literal: true

class CustomerPointAdjustmentRequestsController < ApplicationController
  before_action :set_request, only: %i[show approve reject]
  before_action :authorize_request_access, only: :show

  def index
    requests = PointAdjustmentRequest.where(approver_id: current_user.id)
                                     .or(PointAdjustmentRequest.where(requester_id: current_user.id))
                                     .includes(:customer, :requester, :approver).recent
    requests, pagination = paginate(requests)
    render inertia: "customer_point_adjustment_requests/index", props: {
      requests: requests.map { |request| serialize_request(request) },
      pagination: pagination
    }
  end

  def show
    render inertia: "customer_point_adjustment_requests/show",
           props: { request: serialize_request(@request) }
  end

  def approve
    Customers::CustomerPointAdjustmentRequests::Approve.call(@request, current_user)
    redirect_to point_adjustment_request_path(@request), notice: "ポイント申請を承認しました"
  rescue Customers::CustomerPointAdjustmentRequests::Approve::AlreadyDecided
    redirect_to point_adjustment_request_path(@request), alert: "この申請は処理済みです"
  rescue Customers::CustomerPointAdjustmentRequests::Approve::Unauthorized
    head :forbidden
  rescue Customers::CustomerPointAdjustmentRequests::Approve::SelfApproval
    redirect_to point_adjustment_request_path(@request), alert: "自分の申請は承認できません"
  rescue Customers::CustomerPoints::InvalidAdjustment, Customers::CustomerPoints::ExceedsBalance => e
    redirect_to point_adjustment_request_path(@request), inertia: { errors: { base: e.message } }
  end

  def reject
    Customers::CustomerPointAdjustmentRequests::Reject.call(
      @request, current_user, reason: rejection_params[:decision_reason]
    )
    redirect_to point_adjustment_request_path(@request), notice: "ポイント申請を却下しました"
  rescue Customers::CustomerPointAdjustmentRequests::Reject::AlreadyDecided
    redirect_to point_adjustment_request_path(@request), alert: "この申請は処理済みです"
  rescue Customers::CustomerPointAdjustmentRequests::Reject::Unauthorized
    head :forbidden
  rescue ActiveRecord::RecordInvalid => e
    redirect_to point_adjustment_request_path(@request),
                inertia: { errors: e.record.errors.to_hash(true) }
  end

  private

  def set_request
    @request = PointAdjustmentRequest.includes(:customer, :requester, :approver)
                                     .find(params[:id])
  end

  def authorize_request_access
    raise ActiveRecord::RecordNotFound unless
      [ @request.requester_id, @request.approver_id ].include?(current_user.id)
  end

  def rejection_params
    params.require(:point_adjustment_request).permit(:decision_reason)
  end

  def serialize_request(request)
    {
      id: request.id,
      customer_id: request.customer_id,
      customer_code: request.customer.code,
      customer_name: request.customer.name,
      direction: request.direction,
      direction_label: request.direction_label,
      points: request.points,
      reason: request.reason,
      status: request.status,
      status_label: request.status_label,
      status_color: request.pending? ? "yellow" : "gray",
      decision_reason: request.decision_reason,
      requester_id: request.requester_id,
      requester_name: request.requester.name,
      approver_id: request.approver_id,
      approver_name: request.approver.name,
      decided_at: request.decided_at&.iso8601,
      created_at: request.created_at.iso8601,
      can_decide: request.pending? && request.approver_id == current_user.id &&
        current_user.can?("point_adjustment_requests", "update")
    }
  end
end
