# frozen_string_literal: true

require "rails_helper"

RSpec.describe AiAgentRequestSerializer do
  let(:request) do
    AiAgentRequest.create!(
      action_type: "purchase_order_draft",
      source_type: "ProductVariant",
      source_id: product_variants(:one).id,
      detected_on: Date.current,
      title: "発注下書き",
      body: "単価を確認してください",
      payload: { quantity: 4 },
      result_payload: { record_type: "PurchaseOrder", record_id: 12, reply_draft: "返信案" },
      status: "pending"
    )
  end

  it "keeps the AI request page props and permission-dependent decision flag" do
    user = ai_user_with_screens(%w[ai_agent_requests purchase_orders])

    serialized = described_class.new(request, user: user).base

    expect(serialized).to include(
      id: request.id,
      action_type: "purchase_order_draft",
      action_type_label: "発注下書き",
      status: "pending",
      status_color: "yellow",
      failed: false,
      title: "発注下書き",
      body: "単価を確認してください",
      review_note: "発注下書きの単価は0円で作成されます。発注前に仕入先・数量・単価を確認してください。",
      source_label: product_variants(:one).label,
      source_path: "/purchase_orders",
      result_record_path: "/purchase_orders/12",
      result_record_label: "作成した発注下書き",
      reply_draft: "返信案",
      can_decide: true,
      can_mark_truck_purchase_order_registered: false
    )
    expect(serialized.keys).to contain_exactly(
      :id, :action_type, :action_type_label, :status, :status_label, :status_color, :failed,
      :title, :body, :review_note, :requester_name, :source_label, :source_path, :payload,
      :result_payload, :result_record_path, :result_record_label, :reply_draft, :result_message,
      :can_mark_truck_purchase_order_registered, :decision_reason, :decided_by_name,
      :detected_on, :created_at, :decided_at, :executed_at, :can_decide
    )
  end

  it "does not allow a user without the proposed action permission to decide" do
    user = ai_user_with_screens(%w[ai_agent_requests])

    serialized = described_class.new(request, user: user).base

    expect(serialized[:can_decide]).to be(false)
  end

  it "requires stock placement edit permission before enabling an inventory move decision" do
    source, = create_stock_placement_proposal_stock
    move_request = AiAgentRequest.create!(
      action_type: "stock_move_application",
      source_type: "Stock",
      source_id: source.id,
      detected_on: Date.current,
      title: "在庫移動申請",
      body: "移動元・移動先・数量・理由",
      payload: { destination_shelf_id: 1, quantity: 1, period_days: 90 }
    )
    user = ai_user_with_screens(%w[ai_agent_requests])

    serialized = described_class.new(move_request, user: user).base

    expect(serialized[:source_label]).to include(source.product_variant.sku_label)
    expect(serialized[:can_decide]).to be(false)
  end
end
