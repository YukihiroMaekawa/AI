# frozen_string_literal: true

# 在庫配置提案を、人の承認が必要な在庫移動申請として登録する。
require "set"

class AiAgent::StockMoveRequestGenerator
  ACTION_TYPE = "stock_move_application"

  def self.call(on: Date.current)
    new(on:).call
  end

  def initialize(on:)
    @on = on
  end

  def call
    result = Inventory::StockPlacementSuggestions.call
    pending_stock_ids = AiAgentRequest.where(action_type: ACTION_TYPE, status: "pending")
                                      .pluck(:source_id).to_set
    result.proposals.each do |proposal|
      next if pending_stock_ids.include?(proposal.source_stock.id)

      create_request(proposal, result.period_days)
    end
  end

  private

  def create_request(proposal, period_days)
    stock = proposal.source_stock
    reason = "直近#{period_days}日間の純出荷量#{proposal.net_shipped_quantity}個でA分類の商品を、" \
             "出荷口に近い棚へ配置して出荷作業を効率化するため"

    AiAgentRequest.create_or_find_by!(
      action_type: ACTION_TYPE,
      source_type: "Stock",
      source_id: stock.id,
      detected_on: @on
    ) do |request|
      request.title = "#{stock.product_variant.sku_label}の在庫移動申請"
      request.body = "商品: #{stock.product_variant.sku_label}\n" \
                     "移動元: #{stock.shelf.full_label}\n" \
                     "移動先: #{proposal.destination_shelf.full_label}\n" \
                     "数量: #{proposal.quantity}個\n理由: #{reason}"
      request.payload = {
        source_stock_id: stock.id,
        destination_shelf_id: proposal.destination_shelf.id,
        quantity: proposal.quantity,
        period_days: period_days
      }
      request.status = "pending"
    end
  end
end
