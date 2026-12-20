# frozen_string_literal: true

# 在庫配置提案の表示と確認済み提案の実行。算出と移動はサービスへ委譲する。
class StockPlacementSuggestionsController < ApplicationController
  def index
    suggestions = Inventory::StockPlacementSuggestions.call(period_days: period_days)
    rows, pagination = paginate_array(suggestions.proposals)
    render inertia: "stock_placement_suggestions/index", props: {
      period_days: suggestions.period_days,
      period_options: Reports::AbcAnalysis::PERIOD_DAYS_OPTIONS,
      rows: rows.map { |proposal| StockPlacementSuggestionSerializer.row(proposal) },
      pagination: pagination
    }
  end

  def create
    Inventory::ApplyStockPlacementSuggestion.call(
      source_stock_id: params[:source_stock_id],
      destination_shelf_id: params[:destination_shelf_id],
      quantity: params[:quantity],
      period_days: period_days
    )
    redirect_to stock_placement_suggestions_path(period_days: period_days),
                notice: "在庫配置提案を棚移動として記録しました"
  rescue Inventory::ApplyStockPlacementSuggestion::ProposalNotFound,
         Inventory::ApplyStockPlacementSuggestion::ProposalChanged,
         Inventory::StockTransfer::SameShelf,
         Inventory::StockTransfer::InvalidQuantity,
         Inventory::StockTransfer::ExceedsTransferable,
         Inventory::StockTransfer::DestinationNotFound => e
    redirect_to stock_placement_suggestions_path(period_days: period_days), alert: e.message
  end

  private

  def period_days
    Reports::AbcAnalysis.normalize_period_days(params[:period_days])
  end
end
