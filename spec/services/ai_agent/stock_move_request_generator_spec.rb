# frozen_string_literal: true

require "rails_helper"

RSpec.describe AiAgent::StockMoveRequestGenerator do
  it "creates a pending request with the current move and reason, without duplicating it" do
    source, destination = create_stock_placement_proposal_stock
    proposal = Inventory::StockPlacementSuggestions.call(period_days: 90).proposals.sole

    expect {
      described_class.call(on: Date.current)
    }.to change {
      AiAgentRequest.where(action_type: "stock_move_application", source_id: source.id).count
    }.by(1)

    request = AiAgentRequest.find_by!(action_type: "stock_move_application")
    expect(request).to have_attributes(
      source_type: "Stock",
      source_id: source.id,
      detected_on: Date.current,
      title: "#{source.product_variant.sku_label}の在庫移動申請",
      status: "pending"
    )
    expect(request.body).to include(
      "移動元: #{source.shelf.full_label}",
      "移動先: #{destination.full_label}",
      "数量: #{proposal.quantity}個",
      "理由: 直近90日間の純出荷量4個でA分類"
    )
    expect(request.payload).to include(
      "source_stock_id" => source.id,
      "destination_shelf_id" => destination.id,
      "quantity" => proposal.quantity,
      "period_days" => 90
    )
    expect {
      described_class.call(on: Date.current)
    }.not_to change {
      AiAgentRequest.where(action_type: "stock_move_application", source_id: source.id).count
    }
  end

  it "does not create another request while the stock already has a pending request" do
    source, = create_stock_placement_proposal_stock
    described_class.call(on: Date.current - 1.day)

    expect {
      described_class.call(on: Date.current)
    }.not_to change {
      AiAgentRequest.where(action_type: "stock_move_application", source_id: source.id).count
    }
    expect(AiAgentRequest.find_by!(action_type: "stock_move_application", source_id: source.id))
      .to be_pending
  end
end
