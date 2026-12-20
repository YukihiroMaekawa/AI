# frozen_string_literal: true

# 在庫配置提案の表示用データを組み立てる。
class StockPlacementSuggestionSerializer
  def self.row(proposal)
    {
      source_stock_id: proposal.source_stock.id,
      destination_shelf_id: proposal.destination_shelf.id,
      sku: proposal.product_variant.sku,
      product_name: proposal.product_variant.product_name,
      net_shipped_quantity: proposal.net_shipped_quantity,
      source_shelf_label: proposal.source_stock.shelf.full_label,
      destination_shelf_label: proposal.destination_shelf.full_label,
      quantity: proposal.quantity
    }
  end
end
