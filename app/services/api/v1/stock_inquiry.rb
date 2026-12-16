# frozen_string_literal: true

module Api
  module V1
    # 在庫照会APIの集計。SKUごとの在庫数・引当済み数・期限切れ数・
    # 引当可能数を、全倉庫合計と倉庫別内訳で返す。
    # 引当可能数はロットごとに Stock#allocatable_quantity
    # （在庫数 − 引当済み数 − 期限切れ数、マイナスは0）で丸めて合計する
    # 定義で、引当プランや欠品シミュレーションと同じルールを共有する。
    # 複数SKU分も在庫行を1クエリで読み、N+1 を避ける。
    class StockInquiry
      # variants: 対象SKU（表示順は呼び出し側が決める）
      # warehouse: 指定時はその倉庫の在庫だけを集計する（内訳もその倉庫のみ）
      def initialize(variants, warehouse: nil)
        @variants = variants
        @warehouse = warehouse
      end

      # SKUごとの照会結果（ハッシュの配列）
      def results
        stocks_by_variant = load_stocks.group_by(&:product_variant_id)
        @variants.map do |variant|
          result_for(variant, stocks_by_variant[variant.id] || [])
        end
      end

      private

      def load_stocks
        scope = Stock.where(product_variant_id: @variants.map(&:id))
                     .includes(shelf: { location: :warehouse })
        scope = scope.in_warehouse(@warehouse.id) if @warehouse
        scope.to_a
      end

      def result_for(variant, stocks)
        {
          sku: variant.sku,
          sales_code: variant.sales_code,
          product_code: variant.product_code,
          product_name: variant.product_name,
          color: variant.color,
          size: variant.size,
          **totals(stocks),
          warehouses: warehouse_breakdown(stocks)
        }
      end

      # 倉庫別の内訳（在庫行のある倉庫だけ。倉庫コード順）
      def warehouse_breakdown(stocks)
        stocks.group_by { |stock| stock.shelf.location.warehouse }
              .sort_by { |warehouse, _| warehouse.code }
              .map do |warehouse, grouped|
                {
                  warehouse_code: warehouse.code,
                  warehouse_name: warehouse.name,
                  **totals(grouped)
                }
              end
      end

      def totals(stocks)
        {
          quantity: stocks.sum(&:quantity),
          allocated_quantity: stocks.sum(&:allocated_quantity),
          expired_quantity: stocks.sum(&:expired_quantity),
          allocatable_quantity: stocks.sum(&:allocatable_quantity)
        }
      end
    end
  end
end
