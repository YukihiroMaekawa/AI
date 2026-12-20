# frozen_string_literal: true

class AiAgent::Requests::CreateDeliveryNoticeDraft
  def self.call(request)
    raise AiAgent::Requests::InvalidRequest, "申請対象が配送通知と一致しません" unless
      request.source_type == "Order"

    order = Order.includes(:customer).find(request.source_id)
    raise AiAgent::Requests::InvalidRequest, "配送遅延は解消済みです" unless order.overdue?
    raise AiAgent::Requests::InvalidRequest, "顧客のメールアドレスがありません" if order.customer.email.blank?

    campaign = CustomerMailCampaign.new(
      subject: "注文#{order.order_number}の配送状況のご案内",
      body: request.body,
      segment_conditions: { ai_agent_request_id: request.id }
    )
    campaign.customer_mail_deliveries.build(
      customer: order.customer, email: order.customer.email
    )
    campaign.save!
    { record_type: "CustomerMailCampaign", record_id: campaign.id, delivery_status: "queued" }
  end
end
