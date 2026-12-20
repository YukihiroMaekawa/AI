# frozen_string_literal: true

# 承認済みAI申請の実行先を許可リストに固定する。LLM出力からクラス名や
# 任意の操作を選ばせない。
class AiAgent::RequestExecutor
  InvalidRequest = AiAgent::Requests::InvalidRequest

  ACTION_EXECUTORS = {
    "purchase_order_draft" => AiAgent::Requests::CreatePurchaseOrderDraft,
    "delivery_notice_draft" => AiAgent::Requests::CreateDeliveryNoticeDraft,
    "inquiry_reply_draft" => AiAgent::Requests::CreateInquiryReplyDraft,
    "truck_purchase_order" => AiAgent::Requests::CreateTruckPurchaseOrder,
    "stock_move_application" => AiAgent::Requests::CreateStockMove
  }.freeze

  def self.call(request)
    new(request).call
  end

  def initialize(request)
    @request = request
  end

  def call
    raise InvalidRequest, "人の承認が必要です" unless
      @request.status == "approved" && @request.decided_by_id.present?

    executor = ACTION_EXECUTORS[@request.action_type]
    raise InvalidRequest, "許可されていない操作です" unless executor

    executor.call(@request)
  end
end
