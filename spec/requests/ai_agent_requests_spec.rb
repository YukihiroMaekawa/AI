# frozen_string_literal: true

require "rails_helper"

RSpec.describe "AI agent requests" do
  def request_for(variant, action_type: "purchase_order_draft")
    AiAgentRequest.create!(
      action_type: action_type,
      source_type: "ProductVariant",
      source_id: variant.id,
      detected_on: Date.current,
      title: "在庫下限の発注下書き",
      body: "発注前に単価を確認してください。",
      payload: { quantity: 4 }
    )
  end

  def create_ai_request(action_type:, source_type:, source_id:, body:, payload: {})
    AiAgentRequest.create!(
      action_type: action_type, source_type: source_type, source_id: source_id,
      detected_on: Date.current, title: "AI対応案", body: body, payload: payload
    )
  end

  def truck_purchase_request(warehouse: warehouses(:sub))
    create_truck_purchase_forecast_shortage(warehouse:)
    AiAgent::TruckPurchaseRequestGenerator.call
    AiAgentRequest.find_by!(action_type: "truck_purchase_order", source_id: warehouse.id)
  end

  it "keeps proposals pending without executing them until a human approves" do
    stocked = create_stocked_product(
      code: "AGENT-PENDING", quantity: 1, low_stock_threshold: 5,
      default_supplier: suppliers(:sup_one)
    )
    request = request_for(stocked[:product_variant])

    expect(request).to be_pending
    expect(PurchaseOrder.count).to eq(0)
    expect(AuditLog.where(subject_type: "AiAgentRequest", subject_id: request.id, action: "execute"))
      .not_to exist
    expect {
      AiAgent::RequestExecutor.call(request)
    }.to raise_error(AiAgent::RequestExecutor::InvalidRequest, "人の承認が必要です")
    expect(PurchaseOrder.count).to eq(0)
  end

  it "creates a purchase-order draft exactly once after an authorized human approves" do
    stocked = create_stocked_product(
      code: "AGENT-APPROVE", quantity: 1, low_stock_threshold: 5,
      default_supplier: suppliers(:sup_one)
    )
    request = request_for(stocked[:product_variant])
    user = create_user_with_screens(
      %w[ai_agent_requests purchase_orders],
      email: "ai-agent-approver@example.com",
      role_name: "AI申請承認者"
    )
    sign_in_as(user)

    expect {
      post approve_ai_agent_request_path(request)
    }.to change(PurchaseOrder, :count).by(1)

    purchase_order = PurchaseOrder.order(:id).last
    expect(purchase_order).to be_draft
    expect(purchase_order.supplier).to eq(suppliers(:sup_one))
    expect(purchase_order.purchase_order_lines.first).to have_attributes(
      product_variant: stocked[:product_variant], quantity: 4, unit_price: 0
    )
    expect(request.reload).to have_attributes(
      status: "executed",
      decided_by: user,
      result_message: "承認された下書きを作成しました"
    )
    expect(request.result_payload).to include(
      "record_type" => "PurchaseOrder", "record_id" => purchase_order.id
    )
    expect(AuditLog.where(subject_type: "AiAgentRequest", subject_id: request.id,
                           action: %w[approve create_agent_draft]).count).to eq(2)

    expect { post approve_ai_agent_request_path(request) }.not_to change(PurchaseOrder, :count)
  end

  it "rejects a proposal without changing business records" do
    stocked = create_stocked_product(
      code: "AGENT-REJECT", quantity: 1, low_stock_threshold: 5,
      default_supplier: suppliers(:sup_one)
    )
    request = request_for(stocked[:product_variant])
    sign_in_as(create_user_with_screens(
      %w[ai_agent_requests purchase_orders],
      email: "ai-agent-rejector@example.com",
      role_name: "AI申請却下者"
    ))

    expect {
      post reject_ai_agent_request_path(request),
           params: { ai_agent_request: { decision_reason: "発注数量を再確認します" } }
    }.not_to change(PurchaseOrder, :count)
    expect(request.reload).to have_attributes(
      status: "rejected", decision_reason: "発注数量を再確認します"
    )
  end

  it "requires permission for both the request screen and the proposed action" do
    stocked = create_stocked_product(
      code: "AGENT-AUTH", quantity: 1, low_stock_threshold: 5,
      default_supplier: suppliers(:sup_one)
    )
    request = request_for(stocked[:product_variant])
    sign_in_as(create_user_with_screens(
      %w[ai_agent_requests], email: "ai-agent-readonly@example.com",
      role_name: "AI申請のみ"
    ))

    post approve_ai_agent_request_path(request)

    expect(response).to have_http_status(:forbidden)
    expect(request.reload).to be_pending
    expect(PurchaseOrder.count).to eq(0)
  end

  it "moves stock and records both ledger entries only after an authorized approval" do
    source, destination = create_stock_placement_proposal_stock
    AiAgent::StockMoveRequestGenerator.call
    request = AiAgentRequest.find_by!(action_type: "stock_move_application", source_id: source.id)
    user = create_user_with_screens(
      %w[ai_agent_requests stock_placement_suggestions],
      email: "ai-stock-move-approver@example.com", role_name: "在庫移動申請承認者"
    )
    sign_in_as(user)
    movement_count = StockMovement.count

    expect(request).to be_pending
    expect(request.body).to include(
      "移動元: #{source.shelf.full_label}",
      "移動先: #{destination.full_label}",
      "数量: 8個",
      "理由:"
    )
    expect {
      post approve_ai_agent_request_path(request)
    }.to change { StockMovement.count }.by(2)

    moved_stock = Stock.find_by!(product_variant: source.product_variant, shelf: destination)
    expect(source.reload.quantity).to eq(2)
    expect(moved_stock.quantity).to eq(8)
    expect(StockMovement.where(kind: "transfer_out", shelf: source.shelf,
                               quantity_delta: -8)).to exist
    expect(StockMovement.where(kind: "transfer_in", shelf: destination,
                               quantity_delta: 8)).to exist
    expect(request.reload).to have_attributes(
      status: "executed",
      decided_by: user,
      result_message: "在庫を移動しました"
    )
    expect(request.result_payload).to include(
      "record_type" => "Stock", "record_id" => moved_stock.id
    )
    expect(AuditLog.where(subject_type: "AiAgentRequest", subject_id: request.id,
                           action: %w[approve create_stock_move]).count).to eq(2)
    expect(StockMovement.count).to eq(movement_count + 2)
  end

  it "requires stock placement edit permission to approve an inventory move" do
    source, = create_stock_placement_proposal_stock
    AiAgent::StockMoveRequestGenerator.call
    request = AiAgentRequest.find_by!(action_type: "stock_move_application", source_id: source.id)
    sign_in_as(create_user_with_screens(
      %w[ai_agent_requests],
      email: "ai-stock-move-readonly@example.com", role_name: "在庫移動申請閲覧者"
    ))

    post approve_ai_agent_request_path(request)

    expect(response).to have_http_status(:forbidden)
    expect(request.reload).to be_pending
    expect(source.reload.quantity).to eq(10)
  end

  it "fails an inventory move request if the proposal changed after it was generated" do
    source, = create_stock_placement_proposal_stock
    AiAgent::StockMoveRequestGenerator.call
    request = AiAgentRequest.find_by!(action_type: "stock_move_application", source_id: source.id)
    source.update!(quantity: 9)
    sign_in_as(create_user_with_screens(
      %w[ai_agent_requests stock_placement_suggestions],
      email: "ai-stock-move-stale@example.com", role_name: "在庫移動申請承認者"
    ))

    expect {
      post approve_ai_agent_request_path(request)
    }.not_to change(StockMovement, :count)

    expect(request.reload).to have_attributes(
      status: "failed",
      result_message: "移動可能数が変更されています。提案を確認し直してください"
    )
    expect(source.reload.quantity).to eq(9)
  end

  it "starts a customer notification batch after approval" do
    order = orders(:ord_001)
    request = create_ai_request(
      action_type: "delivery_notice_draft", source_type: "Order", source_id: order.id,
      body: "配送状況を確認しております。", payload: { reason: "配送予定日を過ぎています" }
    )
    sign_in_as(create_user_with_screens(
      %w[ai_agent_requests customer_mails],
      email: "ai-mail-approver@example.com", role_name: "通知下書き承認者"
    ))

    expect {
      post approve_ai_agent_request_path(request)
    }.to change(CustomerMailCampaign, :count).by(1)
      .and change(BatchRun, :count).by(1)

    campaign = CustomerMailCampaign.order(:id).last
    expect(campaign).to have_attributes(body: "配送状況を確認しております。")
    expect(campaign.batch_run).to have_attributes(kind: "customer_mail", status: "queued")
    expect(campaign.customer_mail_deliveries.first).to have_attributes(
      customer: order.customer, status: "queued"
    )
    expect(request.reload).to have_attributes(
      status: "executed",
      result_message: "顧客への配送遅延通知を開始しました",
      result_payload: include(
        "record_type" => "CustomerMailCampaign",
        "record_id" => campaign.id,
        "delivery_status" => "queued"
      )
    )
    expect(AuditLog.where(
      subject_type: "AiAgentRequest", subject_id: request.id, action: "send_delivery_notice"
    )).to exist
  end

  it "classifies an inquiry and stores the reply draft only after approval" do
    inquiry = Inquiry.create!(
      subject: "問い合わせの分類", customer_name: "顧客",
      status: "unhandled", category: "other"
    )
    request = create_ai_request(
      action_type: "inquiry_reply_draft", source_type: "Inquiry", source_id: inquiry.id,
      body: "ご連絡ありがとうございます。", payload: { category: "product" }
    )
    sign_in_as(create_user_with_screens(
      %w[ai_agent_requests inquiries],
      email: "ai-inquiry-approver@example.com", role_name: "問い合わせ申請承認者"
    ))

    expect {
      post approve_ai_agent_request_path(request)
    }.to change { inquiry.reload.category }.from("other").to("product")

    expect(inquiry.inquiry_messages).to be_empty
    expect(request.reload.result_payload).to include(
      "record_type" => "Inquiry", "reply_draft" => "ご連絡ありがとうございます。"
    )
  end

  it "creates a truck purchase order only after an authorized human approves the request" do
    request = truck_purchase_request
    user = create_user_with_screens(
      %w[ai_agent_requests trucks],
      email: "ai-truck-approver@example.com", role_name: "トラック購入承認者"
    )
    sign_in_as(user)
    truck_count = Truck.count

    expect {
      AiAgent::RequestExecutor.call(request)
    }.to raise_error(AiAgent::RequestExecutor::InvalidRequest, "人の承認が必要です")
    expect(TruckPurchaseOrder.count).to eq(0)
    expect(Truck.count).to eq(truck_count)

    expect {
      post approve_ai_agent_request_path(request)
    }.to change(TruckPurchaseOrder, :count).by(1)

    purchase_order = TruckPurchaseOrder.order(:id).last
    expect(purchase_order).to have_attributes(
      ai_agent_request: request,
      warehouse: warehouses(:sub),
      vehicle_type: "2t",
      quantity: 1,
      desired_delivery_on: Date.current + 30.days,
      status: "ordered"
    )
    expect(purchase_order.reason).to include("30日間のトラック過不足予測")
    expect(Truck.count).to eq(truck_count)
    expect(request.reload).to have_attributes(
      status: "executed",
      decided_by: user,
      result_message: include("納車後にトラックマスターへ車両を登録")
    )
    expect(request.result_payload).to include(
      "record_type" => "TruckPurchaseOrder", "record_id" => purchase_order.id
    )
    expect(AuditLog.where(subject_type: "AiAgentRequest", subject_id: request.id,
                           action: %w[approve create_truck_purchase_order]).count).to eq(2)
    expect(AuditLog.where(subject_type: "TruckPurchaseOrder", subject_id: purchase_order.id))
      .to exist

    truck = Truck.create!(
      vehicle_number: "PURCHASED-TRUCK",
      registration_number: "品川 500 あ 1111",
      vehicle_type: "2t",
      capacity: 200,
      warehouse: warehouses(:sub),
      status: "active",
      inspection_due_on: Date.current + 1.year
    )
    expect(truck).to be_persisted
    expect {
      post mark_truck_purchase_order_registered_ai_agent_request_path(request)
    }.to change { purchase_order.reload.status }.from("ordered").to("registered")
    expect(purchase_order.registered_at).to be_present
  end

  it "requires truck master permission to approve a truck purchase request" do
    request = truck_purchase_request
    sign_in_as(create_user_with_screens(
      %w[ai_agent_requests],
      email: "ai-truck-readonly@example.com", role_name: "トラック購入閲覧者"
    ))

    post approve_ai_agent_request_path(request)

    expect(response).to have_http_status(:forbidden)
    expect(request.reload).to be_pending
    expect(TruckPurchaseOrder.count).to eq(0)
  end
end
