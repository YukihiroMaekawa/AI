# frozen_string_literal: true

# 承認済みAI申請の実行先を許可リストに固定する。LLM出力からクラス名や
# 任意の操作を選ばせない。
class AiAgent::RequestExecutor
  class InvalidRequest < StandardError; end

  def self.call(request)
    new(request).call
  end

  def initialize(request)
    @request = request
  end

  def call
    unless @request.status == "approved" && @request.decided_by_id.present?
      raise InvalidRequest, "人の承認が必要です"
    end

    case @request.action_type
    when "purchase_order_draft"
      create_purchase_order_draft
    when "delivery_notice_draft"
      create_delivery_notice_draft
    when "inquiry_reply_draft"
      create_inquiry_reply_draft
    else
      raise InvalidRequest, "許可されていない操作です"
    end
  end

  private

  def create_purchase_order_draft
    raise InvalidRequest, "申請対象が発注下書きと一致しません" unless
      @request.source_type == "ProductVariant"

    variant = ProductVariant.includes(:product_registry).find(@request.source_id)
    registry = variant.product_registry
    supplier = registry.default_supplier
    warehouse = Warehouse.default
    raise InvalidRequest, "既定仕入先または倉庫がありません" unless supplier && warehouse

    alert = Inventory::LowStockAlerts.all.find do |entry|
      entry[:product_variant].id == variant.id
    end
    raise InvalidRequest, "在庫下限は解消済みです" unless alert
    quantity = registry.low_stock_threshold - alert[:unallocated_quantity]
    raise InvalidRequest, "発注数量が不正です" unless quantity.positive?

    purchase_order = PurchaseOrder.new(
      supplier: supplier, warehouse: warehouse,
      order_date: Date.current, desired_delivery_date: 1.week.from_now.to_date
    )
    purchase_order.purchase_order_lines.build(
      product_variant: variant, quantity: quantity, unit_price: 0, tax_rate: variant.tax_rate
    )
    purchase_order.save!
    { record_type: "PurchaseOrder", record_id: purchase_order.id }
  end

  def create_delivery_notice_draft
    raise InvalidRequest, "申請対象が配送通知と一致しません" unless @request.source_type == "Order"

    order = Order.includes(:customer).find(@request.source_id)
    raise InvalidRequest, "配送遅延は解消済みです" unless order.overdue?
    raise InvalidRequest, "顧客のメールアドレスがありません" if order.customer.email.blank?

    campaign = CustomerMailCampaign.new(
      subject: "注文#{order.order_number}の配送状況のご案内",
      body: @request.body,
      segment_conditions: { ai_agent_request_id: @request.id }
    )
    campaign.customer_mail_deliveries.build(
      customer: order.customer, email: order.customer.email
    )
    campaign.save!
    { record_type: "CustomerMailCampaign", record_id: campaign.id, delivery_status: "queued" }
  end

  def create_inquiry_reply_draft
    raise InvalidRequest, "申請対象が問い合わせと一致しません" unless @request.source_type == "Inquiry"

    inquiry = Inquiry.find(@request.source_id)
    raise InvalidRequest, "対応済みの問い合わせです" unless inquiry.unhandled?

    category = @request.payload.fetch("category")
    raise InvalidRequest, "許可されていない問い合わせ分類です" unless Inquiry::CATEGORIES.key?(category)

    inquiry.update!(category: category)
    { record_type: "Inquiry", record_id: inquiry.id, reply_draft: @request.body }
  end
end
