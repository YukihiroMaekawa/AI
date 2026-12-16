# frozen_string_literal: true

module Api
  module V1
    # 在庫のコード形式の表現（Webhook のペイロードで使う）。
    # 商品・倉庫・ロケーション・棚はすべてコードで表す。
    class StockSerializer
      def initialize(stock)
        @stock = stock
      end

      def as_json
        shelf = @stock.shelf
        location = shelf.location
        {
          sku: @stock.product_variant.sku,
          product_name: @stock.product_variant.product_name,
          warehouse_code: location.warehouse.code,
          location_code: location.code,
          shelf_code: shelf.code,
          lot_number: @stock.lot_number,
          expiry_date: @stock.expiry_date&.iso8601,
          quantity: @stock.quantity,
          allocated_quantity: @stock.allocated_quantity,
          available_quantity: @stock.available_quantity,
          expired_quantity: @stock.expired_quantity
        }
      end
    end
  end
end
