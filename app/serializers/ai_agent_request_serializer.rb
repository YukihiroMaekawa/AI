# frozen_string_literal: true

class AiAgentRequestSerializer
  def initialize(request, user:)
    @request = request
    @user = user
  end

  def base
    source = @request.source_record
    {
      id: @request.id,
      action_type: @request.action_type,
      action_type_label: @request.action_type_label,
      status: @request.status,
      status_label: @request.status_label,
      status_color: status_color,
      failed: @request.status == "failed",
      title: @request.title,
      body: @request.body,
      review_note: review_note,
      requester_name: @request.requester_name,
      source_label: source_label(source),
      source_path: source_path(source),
      payload: @request.payload,
      result_payload: @request.result_payload,
      result_record_path: result_record_path,
      result_record_label: result_record_label,
      can_mark_truck_purchase_order_registered: can_mark_truck_purchase_order_registered?,
      reply_draft: @request.result_payload["reply_draft"],
      result_message: @request.result_message,
      decision_reason: @request.decision_reason,
      decided_by_name: @request.decided_by&.name,
      detected_on: @request.detected_on.iso8601,
      created_at: @request.created_at.iso8601,
      decided_at: @request.decided_at&.iso8601,
      executed_at: @request.executed_at&.iso8601,
      can_decide: @request.pending? &&
        @user.can?("ai_agent_requests", "update") &&
        request_permission?
    }
  end

  private

  def request_permission?
    permission = {
      "purchase_order_draft" => [ "purchase_orders", "create" ],
      "delivery_notice_draft" => [ "customer_mails", "create" ],
      "inquiry_reply_draft" => [ "inquiries", "update" ],
      "truck_purchase_order" => [ "trucks", "create" ],
      "stock_move_application" => [ "stock_placement_suggestions", "update" ]
    }[@request.action_type]
    permission && @user.can?(*permission)
  end

  def source_path(source)
    return unless source

    case @request.source_type
    when "ProductVariant" then "/purchase_orders"
    when "Order" then Rails.application.routes.url_helpers.orders_path(order_number: source.order_number)
    when "Inquiry" then "/inquiries/#{source.id}"
    when "Warehouse" then "/trucks?warehouse_id=#{source.id}"
    when "Stock" then "/stocks"
    end
  end

  def source_label(source)
    return "対象データ ##{@request.source_id}" unless source
    return source.label if source.respond_to?(:label)
    return "#{source.product_variant.sku_label}（#{source.shelf.full_label}）" if
      source.is_a?(Stock)
    return "注文 #{source.order_number}" if source.respond_to?(:order_number)
    return "問い合わせ #{source.subject}" if source.respond_to?(:subject)

    "対象データ ##{@request.source_id}"
  end

  def result_record_path
    record_id = @request.result_payload["record_id"]
    return unless record_id.is_a?(Integer)

    case @request.result_payload["record_type"]
    when "PurchaseOrder"
      Rails.application.routes.url_helpers.purchase_order_path(record_id)
    when "CustomerMailCampaign"
      Rails.application.routes.url_helpers.customer_mail_path(record_id)
    when "TruckPurchaseOrder"
      "/trucks"
    when "Stock"
      "/stocks"
    end
  end

  def result_record_label
    case @request.result_payload["record_type"]
    when "PurchaseOrder" then "作成した発注下書き"
    when "CustomerMailCampaign" then "作成した通知下書き（送信していません）"
    when "TruckPurchaseOrder" then "納車後にトラックマスターへ登録"
    when "Stock" then "移動先在庫"
    end
  end

  def can_mark_truck_purchase_order_registered?
    order = @request.truck_purchase_order
    @request.status == "executed" && order&.ordered? &&
      @user.can?("ai_agent_requests", "update") && @user.can?("trucks", "create")
  end

  def status_color
    return "yellow" if @request.pending?
    return "red" if @request.status == "failed"

    "gray"
  end

  def review_note
    return unless @request.action_type == "purchase_order_draft"

    "発注下書きの単価は0円で作成されます。発注前に仕入先・数量・単価を確認してください。"
  end
end
