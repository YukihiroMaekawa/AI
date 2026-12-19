# frozen_string_literal: true

# AIが申請した対応案を人が確認する画面。承認・却下はサービス層で
# 再ロック・再検証し、承認後だけ許可済みの下書き作成を実行する。
class AiAgentRequestsController < ApplicationController
  before_action :set_request, only: %i[show approve reject]

  def index
    requests, pagination = paginate(AiAgentRequest.includes(:decided_by).recent)
    render inertia: "ai_agent_requests/index", props: {
      requests: requests.map { |request| serialize_request(request) },
      pagination: pagination
    }
  end

  def show
    render inertia: "ai_agent_requests/show",
           props: { request: serialize_request(@request) }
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

  private

  def set_request
    @request = AiAgentRequest.find(params[:id])
  end

  def rejection_params
    params.fetch(:ai_agent_request, {}).permit(:decision_reason)
  end

  def serialize_request(request)
    source = request.source_record
    {
      id: request.id,
      action_type: request.action_type,
      action_type_label: request.action_type_label,
      status: request.status,
      status_label: request.status_label,
      status_color: status_color(request),
      failed: request.status == "failed",
      title: request.title,
      body: request.body,
      review_note: review_note(request),
      requester_name: request.requester_name,
      source_label: source_label(request, source),
      source_path: source_path(request, source),
      payload: request.payload,
      result_payload: request.result_payload,
      result_record_path: result_record_path(request),
      result_record_label: result_record_label(request),
      reply_draft: request.result_payload["reply_draft"],
      result_message: request.result_message,
      decision_reason: request.decision_reason,
      decided_by_name: request.decided_by&.name,
      detected_on: request.detected_on.iso8601,
      created_at: request.created_at.iso8601,
      decided_at: request.decided_at&.iso8601,
      executed_at: request.executed_at&.iso8601,
      can_decide: request.pending? &&
        current_user.can?("ai_agent_requests", "update") &&
        request_permission?(request)
    }
  end

  def request_permission?(request)
    permission = {
      "purchase_order_draft" => [ "purchase_orders", "create" ],
      "delivery_notice_draft" => [ "customer_mails", "create" ],
      "inquiry_reply_draft" => [ "inquiries", "update" ]
    }[request.action_type]
    permission && current_user.can?(*permission)
  end

  def source_path(request, source)
    return unless source

    {
      "ProductVariant" => "/purchase_orders",
      "Order" => Rails.application.routes.url_helpers.orders_path(order_number: source.order_number),
      "Inquiry" => "/inquiries/#{source.id}"
    }[request.source_type]
  end

  def source_label(request, source)
    return "対象データ ##{request.source_id}" unless source
    return source.label if source.respond_to?(:label)
    return "注文 #{source.order_number}" if source.respond_to?(:order_number)
    return "問い合わせ #{source.subject}" if source.respond_to?(:subject)

    "対象データ ##{request.source_id}"
  end

  def result_record_path(request)
    record_id = request.result_payload["record_id"]
    return unless record_id.is_a?(Integer)

    case request.result_payload["record_type"]
    when "PurchaseOrder"
      Rails.application.routes.url_helpers.purchase_order_path(record_id)
    when "CustomerMailCampaign"
      Rails.application.routes.url_helpers.customer_mail_path(record_id)
    end
  end

  def result_record_label(request)
    case request.result_payload["record_type"]
    when "PurchaseOrder" then "作成した発注下書き"
    when "CustomerMailCampaign" then "作成した通知下書き（送信していません）"
    end
  end

  def status_color(request)
    return "yellow" if request.pending?
    return "red" if request.status == "failed"

    "gray"
  end

  def review_note(request)
    return unless request.action_type == "purchase_order_draft"

    "発注下書きの単価は0円で作成されます。発注前に仕入先・数量・単価を確認してください。"
  end
end
