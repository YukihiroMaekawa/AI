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
    date = Date.current
    allow(AiAgent::DeliveryNoticeGenerator).to receive(:call)
      .with(order: order, today: date)
      .and_return("配送遅延をお詫びいたします。")
    allow(AiAgent::InquiryProposalGenerator).to receive(:call)
      .with(inquiry: inquiry)
      .and_return(category: "delivery", reply_draft: "配送状況を確認いたします。")
    expect(AiAgent::StockMoveRequestGenerator).to receive(:call).with(on: date).twice

    expect { described_class.call(on: date) }.to change(AiAgentRequest, :count).by(3)

    expect(AiAgentRequest.pluck(:action_type)).to contain_exactly(
      "purchase_order_draft", "delivery_notice_draft", "inquiry_reply_draft"
    )
    expect(AiAgentRequest.find_by!(action_type: "purchase_order_draft").payload)
      .to include("quantity" => 4)
    delivery_request = AiAgentRequest.find_by!(action_type: "delivery_notice_draft")
    expect(delivery_request).to have_attributes(
      source_type: "Order",
      source_id: order.id,
      body: "配送遅延をお詫びいたします。",
      payload: include(
        "reason" => "配送予定日（#{order.delivery_date.iso8601}）を1日過ぎても配送完了扱いではないため"
      )
    )
    inquiry_request = AiAgentRequest.find_by!(source_type: "Inquiry", source_id: inquiry.id)
    expect(inquiry_request).to have_attributes(
      body: "配送状況を確認いたします。",
      payload: include("category" => "delivery")
    )

    expect { described_class.call(on: date) }.not_to change(AiAgentRequest, :count)
    expect(AiAgent::DeliveryNoticeGenerator).to have_received(:call).once
    expect(order.reload).to be_overdue
  end

  it "does not create a delivery notice request when AI generation fails" do
    order = create_order_with_line(
      order_number: "AGENT-OVERDUE-FAILED",
      product: product_variants(:one),
      quantity: 1,
      delivery_date: Date.current - 1
    )
    allow(AiAgent::TruckPurchaseRequestGenerator).to receive(:call)
    allow(AiAgent::StockMoveRequestGenerator).to receive(:call)
    allow(AiAgent::DeliveryNoticeGenerator).to receive(:call)
      .and_raise(AiAssistant::GeminiClient::Error.new(:timeout, "timeout"))

    expect {
      described_class.call(on: Date.current)
    }.not_to change { AiAgentRequest.where(action_type: "delivery_notice_draft").count }
    expect(order).to be_overdue
  end

  it "does not propose purchasing when the product has no default supplier" do
    create_stocked_product(code: "AGENT-NOSUP", quantity: 0, low_stock_threshold: 5)

    expect { described_class.call(on: Date.current) }.not_to change {
      AiAgentRequest.where(action_type: "purchase_order_draft").count
    }
  end

  it "submits a truck purchase request for forecast shortages after transfer proposals" do
    warehouse = warehouses(:sub)
    create_truck_purchase_forecast_shortage(warehouse:)
    date = Date.current

    expect {
      described_class.call(on: date)
    }.to change { AiAgentRequest.where(action_type: "truck_purchase_order").count }.by(1)

    request = AiAgentRequest.find_by!(action_type: "truck_purchase_order")
    expect(request).to have_attributes(
      source_type: "Warehouse",
      source_id: warehouse.id,
      detected_on: date,
      title: "#{warehouse.label}のトラック購入申請",
      status: "pending"
    )
    expect(request.body).to include(
      "車種: 2t", "台数: 1台", "所属倉庫: #{warehouse.label}",
      "希望納車時期: #{(date + 30.days).iso8601}", "30日間のトラック過不足予測"
    )
    expect(request.payload).to include(
      "vehicle_type" => "2t", "quantity" => 1,
      "warehouse_id" => warehouse.id, "period_days" => 30,
      "desired_delivery_on" => (date + 30.days).iso8601
    )
    expect { described_class.call(on: date) }.not_to change(AiAgentRequest, :count)
  end

  it "does not request a purchase when a surplus-truck transfer covers the shortage" do
    target = warehouses(:sub)
    create_truck_purchase_forecast_shortage(warehouse: target)
    Truck.create!(
      vehicle_number: "FLEET-SURPLUS",
      registration_number: "品川 500 あ 9876",
      vehicle_type: "2t",
      capacity: 200,
      warehouse: warehouses(:main),
      status: "active",
      inspection_due_on: Date.current + 1.year
    )

    expect {
      AiAgent::TruckPurchaseRequestGenerator.call(on: Date.current)
    }.not_to change { AiAgentRequest.where(action_type: "truck_purchase_order").count }
  end

  it "does not duplicate a pending purchase request or an outstanding order" do
    warehouse = warehouses(:sub)
    create_truck_purchase_forecast_shortage(warehouse:)
    request = AiAgentRequest.create!(
      action_type: "truck_purchase_order",
      source_type: "Warehouse",
      source_id: warehouse.id,
      detected_on: Date.current - 1,
      title: "既存の購入申請",
      body: "購入内容",
      payload: { quantity: 1 }
    )

    expect {
      AiAgent::TruckPurchaseRequestGenerator.call
    }.not_to change { AiAgentRequest.where(action_type: "truck_purchase_order").count }

    request.update!(status: "executed")
    TruckPurchaseOrder.create!(
      ai_agent_request: request,
      warehouse: warehouse,
      vehicle_type: "2t",
      quantity: 1,
      desired_delivery_on: Date.current + 30.days,
      reason: "発注済み"
    )

    expect {
      AiAgent::TruckPurchaseRequestGenerator.call
    }.not_to change { AiAgentRequest.where(action_type: "truck_purchase_order").count }
  end
end
