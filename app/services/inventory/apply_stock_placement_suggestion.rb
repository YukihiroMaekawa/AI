# frozen_string_literal: true

# 提案がまだ有効で、数量も閲覧時と一致することを確認してから在庫を移す。
class Inventory::ApplyStockPlacementSuggestion
  class ProposalNotFound < StandardError; end
  class ProposalChanged < StandardError; end

  def self.call(source_stock_id:, destination_shelf_id:, quantity:, period_days:)
    new(source_stock_id: source_stock_id, destination_shelf_id: destination_shelf_id,
        quantity: quantity, period_days: period_days).call
  end

  def initialize(source_stock_id:, destination_shelf_id:, quantity:, period_days:)
    @source_stock_id = Integer(source_stock_id)
    @destination_shelf_id = Integer(destination_shelf_id)
    @quantity = Integer(quantity)
    @period_days = period_days
  rescue ArgumentError, TypeError
    raise ProposalNotFound
  end

  def call
    proposal = Inventory::StockPlacementSuggestions.call(period_days: @period_days).proposals.find do |candidate|
      candidate.source_stock.id == @source_stock_id &&
        candidate.destination_shelf.id == @destination_shelf_id
    end
    raise ProposalNotFound, "有効な在庫配置提案が見つかりません。画面を更新してください" if proposal.nil?
    raise ProposalChanged, "移動可能数が変更されています。提案を確認し直してください" unless
      proposal.quantity == @quantity

    Inventory::StockTransfer.new(proposal.source_stock).call(
      destination_shelf: proposal.destination_shelf,
      quantity: proposal.quantity,
      expected_transferable_quantity: proposal.quantity
    )
  rescue Inventory::StockTransfer::ExpectedTransferableChanged => e
    raise ProposalChanged, e.message
  end
end
