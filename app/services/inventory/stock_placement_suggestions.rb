# frozen_string_literal: true

# 出荷実績の多いSKUを出荷口に近い棚へ移す具体的な提案を作る。
# ABC分析の分類と出荷実績集計を共有し、倉庫ごとの最優先ロケーションに
# ある棚を移動先とする。移動可能数は在庫行ごとに算出する。
class Inventory::StockPlacementSuggestions
  Proposal = Struct.new(
    :product_variant, :source_stock, :destination_shelf, :net_shipped_quantity, :quantity,
    keyword_init: true
  )

  Result = Struct.new(:period_days, :proposals, keyword_init: true)

  def self.call(period_days: Reports::AbcAnalysis::DEFAULT_PERIOD_DAYS)
    new(period_days: period_days).call
  end

  def initialize(period_days:)
    @period_days = Reports::AbcAnalysis.normalize_period_days(period_days)
  end

  def call
    popular_rows = Reports::AbcAnalysis.new(period_days: @period_days).rows
                                      .select { |row| row.classification == "A" }
                                      .index_by { |row| row.product_variant.id }
    return Result.new(period_days: @period_days, proposals: []) if popular_rows.empty?

    destinations = nearest_shelves_by_warehouse
    proposals = Stock.includes(product_variant: :product, shelf: { location: :warehouse })
                     .joins(product_variant: :product, shelf: { location: :warehouse })
                     .where(product_variant_id: popular_rows.keys)
                     .where("stocks.quantity > 0")
                     .order("locations.priority DESC", "warehouses.code", "products.code",
                            "shelves.code", "stocks.id")
                     .filter_map do |stock|
      destination = destinations[stock.shelf.location.warehouse_id]
      quantity = stock.allocatable_quantity
      next if destination.nil? || quantity.zero?
      next unless stock.shelf.location.priority > destination.location.priority

      row = popular_rows.fetch(stock.product_variant_id)
      Proposal.new(product_variant: stock.product_variant,
                   source_stock: stock,
                   destination_shelf: destination,
                   net_shipped_quantity: row.net_shipped_quantity,
                   quantity: quantity)
    end

    Result.new(period_days: @period_days, proposals: proposals)
  end

  private

  def nearest_shelves_by_warehouse
    Shelf.includes(:location).joins(:location)
         .order("locations.warehouse_id", "locations.priority", "locations.code", "shelves.code")
         .each_with_object({}) do |shelf, shelves|
      shelves[shelf.location.warehouse_id] ||= shelf
    end
  end
end
