# frozen_string_literal: true

# 検知は既存ドメインのサーバー側判定を使う。AIは通知・返信下書きを生成し、
# 各対応案は人が承認するまで実行しない。
class AiAgent::Monitor
  def self.call(on: Date.current)
    new(on: on).call
  end

  def initialize(on:)
    @on = on
  end

  def call
    create_purchase_order_requests
    AiAgent::TruckPurchaseRequestGenerator.call(on: @on)
    AiAgent::StockMoveRequestGenerator.call(on: @on)
    create_delivery_notice_requests
    create_inquiry_reply_requests
  end

  private

  def create_purchase_order_requests
    warehouse = Warehouse.default
    return unless warehouse

    Inventory::LowStockAlerts.all.each do |alert|
      variant = alert[:product_variant]
      registry = variant.product_registry
      next unless registry.default_supplier

      quantity = registry.low_stock_threshold - alert[:unallocated_quantity]
      next unless quantity.positive?

      create_request(
        action_type: "purchase_order_draft",
        source_type: "ProductVariant",
        source_id: variant.id,
        title: "#{variant.sku_label}の発注下書き",
        body: "在庫下限を#{quantity}点下回っています。仕入先と倉庫を確認し、発注下書きを作成してください。",
        payload: { quantity: quantity }
      )
    end
  end

  def create_delivery_notice_requests
    Order.overdue(@on).includes(:customer).find_each do |order|
      next if order.customer.email.blank?

      create_delivery_notice_request(order)
    end
  end

  def create_delivery_notice_request(order)
    return if request_exists?("delivery_notice_draft", "Order", order.id)

    notification = AiAgent::DeliveryNoticeGenerator.call(order: order, today: @on)
    days_overdue = order.days_overdue(@on)
    create_request(
      action_type: "delivery_notice_draft",
      source_type: "Order",
      source_id: order.id,
      title: "注文#{order.order_number}の配送遅延通知下書き",
      body: notification,
      payload: {
        reason: "配送予定日（#{order.delivery_date.iso8601}）を#{days_overdue}日過ぎても" \
                "配送完了扱いではないため"
      }
    )
  rescue AiAssistant::GeminiClient::Error => e
    Rails.logger.warn("AI配送遅延通知を作成できませんでした: #{e.kind}")
  end

  def create_inquiry_reply_requests
    Inquiry.unhandled.includes(:inquiry_messages).find_each do |inquiry|
      create_inquiry_reply_request(inquiry)
    end
  end

  def create_inquiry_reply_request(inquiry)
    return if request_exists?("inquiry_reply_draft", "Inquiry", inquiry.id)

    proposal = AiAgent::InquiryProposalGenerator.call(inquiry: inquiry)
    create_request(
      action_type: "inquiry_reply_draft",
      source_type: "Inquiry",
      source_id: inquiry.id,
      title: "問い合わせ「#{inquiry.subject}」の分類・返信下書き",
      body: proposal.fetch(:reply_draft),
      payload: { category: proposal.fetch(:category) }
    )
  rescue AiAssistant::GeminiClient::Error => e
    Rails.logger.warn("AI問い合わせ提案を作成できませんでした: #{e.kind}")
  end

  def create_request(action_type:, source_type:, source_id:, title:, body:, payload:)
    AiAgentRequest.create_or_find_by!(
      action_type: action_type,
      source_type: source_type,
      source_id: source_id,
      detected_on: @on
    ) do |request|
      request.title = title
      request.body = body
      request.payload = payload
      request.status = "pending"
    end
  end

  def request_exists?(action_type, source_type, source_id)
    AiAgentRequest.exists?(
      action_type: action_type, source_type: source_type, source_id: source_id,
      detected_on: @on
    )
  end
end
