# frozen_string_literal: true

class AiAgent::Requests::CreateStockMove
  InvalidRequest = AiAgent::RequestExecutor::InvalidRequest

  def self.call(request)
    new(request).call
  end

  def initialize(request)
    @request = request
  end

  def call
    unless @request.action_type == AiAgent::StockMoveRequestGenerator::ACTION_TYPE &&
           @request.source_type == "Stock"
      raise InvalidRequest, "申請対象が在庫移動と一致しません"
    end

    payload = @request.payload
    moved_stock = Inventory::ApplyStockPlacementSuggestion.call(
      source_stock_id: @request.source_id,
      destination_shelf_id: payload.fetch("destination_shelf_id"),
      quantity: payload.fetch("quantity"),
      period_days: Reports::AbcAnalysis.normalize_period_days(payload.fetch("period_days"))
    )
    { record_type: "Stock", record_id: moved_stock.id }
  rescue Inventory::ApplyStockPlacementSuggestion::ProposalNotFound,
         Inventory::ApplyStockPlacementSuggestion::ProposalChanged,
         Inventory::StockTransfer::SameShelf,
         Inventory::StockTransfer::InvalidQuantity,
         Inventory::StockTransfer::ExceedsTransferable,
         Inventory::StockTransfer::DestinationNotFound => e
    raise InvalidRequest, e.message
  rescue ArgumentError, KeyError, TypeError
    raise InvalidRequest, "在庫移動申請の内容を確認してください"
  end
end
