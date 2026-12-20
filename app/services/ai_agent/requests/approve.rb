# frozen_string_literal: true

class AiAgent::Requests::Approve
  class Unauthorized < StandardError; end
  class AlreadyDecided < StandardError; end

  def self.call(request, user)
    new(request, user).call
  end

  def initialize(request, user)
    @request = request
    @user = user
  end

  def call
    raise Unauthorized unless authorized?

    @request.with_lock do
      raise AlreadyDecided unless @request.pending?

      @request.update!(status: "approved", decided_by: @user, decided_at: Time.current)
      execute
    end
    @request
  end

  private

  def authorized?
    permission = {
      "purchase_order_draft" => [ "purchase_orders", "create" ],
      "delivery_notice_draft" => [ "customer_mails", "create" ],
      "inquiry_reply_draft" => [ "inquiries", "update" ],
      "truck_purchase_order" => [ "trucks", "create" ],
      "stock_move_application" => [ "stock_placement_suggestions", "update" ]
    }[@request.action_type]
    permission && @user.can?("ai_agent_requests", "update") && @user.can?(*permission)
  end

  def execute
    result = AiAgentRequest.transaction(requires_new: true) do
      AiAgent::RequestExecutor.call(@request)
    end
    @request.update!(
      status: "executed", result_payload: result,
      result_message: result_message(result), executed_at: Time.current
    )
    action = audit_action
    record_event(action)
  rescue AiAgent::RequestExecutor::InvalidRequest, ActiveRecord::RecordNotFound,
         ActiveRecord::RecordInvalid => e
    @request.update!(status: "failed", result_message: e.message, executed_at: Time.current)
    action = audit_action
    record_event(action, result: "failure")
  end

  def result_message(result)
    return "トラック購入発注を作成しました。納車後にトラックマスターへ車両を登録してください。" if
      result[:record_type] == "TruckPurchaseOrder"
    return "在庫を移動しました" if result[:record_type] == "Stock"
    return "顧客への配送遅延通知を開始しました" if
      result[:record_type] == "CustomerMailCampaign"

    "承認された下書きを作成しました"
  end

  def audit_action
    {
      "delivery_notice_draft" => "send_delivery_notice",
      "truck_purchase_order" => "create_truck_purchase_order",
      "stock_move_application" => "create_stock_move"
    }.fetch(@request.action_type, "create_agent_draft")
  end

  def record_event(action, result: "success")
    AuditLog.record!(
      channel: "screen", feature: "ai_agent_requests", action: action, result: result,
      subject: @request, user: @user, details: { "action_type" => @request.action_type }
    )
    AuditContext.count_change!
  end
end
