# frozen_string_literal: true

require "rails_helper"

RSpec.describe AiAgent::Monitor do
  it "submits deduplicated proposals for low stock, overdue orders, and inquiries" do
    stocked = create_stocked_product(
      code: "AGENT-LOW", quantity: 1, low_stock_threshold: 5,
      default_supplier: suppliers(:sup_one)
    )
    order = create_order_with_line(
      order_number: "AGENT-OVERDUE", product: stocked[:product_variant], quantity: 1,
      delivery_date: Date.current - 1
    )
    inquiry = Inquiry.create!(
      subject: "配送状況の確認", customer_name: "問い合わせ顧客",
      status: "unhandled", category: "other"
    )
    inquiry.inquiry_messages.create!(sender_type: "customer", body: "到着予定を教えてください")
    orders(:ord_001).update!(delivery_date: Date.current)
    allow(AiAgent::InquiryProposalGenerator).to receive(:call)
      .with(inquiry: inquiry)
      .and_return(category: "delivery", reply_draft: "配送状況を確認いたします。")
    date = Date.current

    expect { described_class.call(on: date) }.to change(AiAgentRequest, :count).by(3)

    expect(AiAgentRequest.pluck(:action_type)).to contain_exactly(
      "purchase_order_draft", "delivery_notice_draft", "inquiry_reply_draft"
    )
    expect(AiAgentRequest.find_by!(action_type: "purchase_order_draft").payload)
      .to include("quantity" => 4)
    inquiry_request = AiAgentRequest.find_by!(source_type: "Inquiry", source_id: inquiry.id)
    expect(inquiry_request).to have_attributes(
      body: "配送状況を確認いたします。",
      payload: include("category" => "delivery")
    )

    expect { described_class.call(on: date) }.not_to change(AiAgentRequest, :count)
    expect(order.reload).to be_overdue
  end

  it "does not propose purchasing when the product has no default supplier" do
    create_stocked_product(code: "AGENT-NOSUP", quantity: 0, low_stock_threshold: 5)

    expect { described_class.call(on: Date.current) }.not_to change {
      AiAgentRequest.where(action_type: "purchase_order_draft").count
    }
  end
end
