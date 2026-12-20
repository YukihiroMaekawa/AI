# frozen_string_literal: true

# AIが申請した対応案を人が確認する画面。承認・却下はサービス層で
# 再ロック・再検証し、承認後だけ許可済みの下書き作成を実行する。
class AiAgentRequestsController < ApplicationController
  before_action :set_request, only: %i[show approve reject mark_truck_purchase_order_registered]

  def index
    requests, pagination = paginate(AiAgentRequest.includes(:decided_by).recent)
    render inertia: "ai_agent_requests/index", props: {
      requests: requests.map { |request| AiAgentRequestSerializer.new(request, user: current_user).base },
      pagination: pagination
    }
  end

  def show
    render inertia: "ai_agent_requests/show",
           props: { request: AiAgentRequestSerializer.new(@request, user: current_user).base }
  end

  def approve
    AiAgent::Requests::Approve.call(@request, current_user)
    redirect_to ai_agent_request_path(@request), notice: "AI申請を承認して下書きを作成しました"
  rescue AiAgent::Requests::Approve::AlreadyDecided
    redirect_to ai_agent_request_path(@request), alert: "この申請は既に処理されています"
  rescue AiAgent::Requests::Approve::Unauthorized
    head :forbidden
  end

  def reject
    AiAgent::Requests::Reject.call(
      @request, current_user, reason: rejection_params[:decision_reason]
    )
    redirect_to ai_agent_request_path(@request), notice: "AI申請を却下しました"
  rescue AiAgent::Requests::Reject::AlreadyDecided
    redirect_to ai_agent_request_path(@request), alert: "この申請は既に処理されています"
  rescue AiAgent::Requests::Reject::Unauthorized
    head :forbidden
  rescue ActiveRecord::RecordInvalid => e
    redirect_to ai_agent_request_path(@request),
                inertia: { errors: e.record.errors.to_hash(true) }
  end

  def mark_truck_purchase_order_registered
    AiAgent::Requests::MarkTruckPurchaseOrderRegistered.call(@request, current_user)
    redirect_to ai_agent_request_path(@request), notice: "トラック購入発注を登録済みにしました"
  rescue AiAgent::Requests::MarkTruckPurchaseOrderRegistered::AlreadyRegistered
    redirect_to ai_agent_request_path(@request), alert: "このトラック購入発注は既に登録済みです"
  rescue AiAgent::Requests::MarkTruckPurchaseOrderRegistered::Unauthorized
    head :forbidden
  end

  private

  def set_request
    @request = AiAgentRequest.find(params[:id])
  end

  def rejection_params
    params.fetch(:ai_agent_request, {}).permit(:decision_reason)
  end
end
