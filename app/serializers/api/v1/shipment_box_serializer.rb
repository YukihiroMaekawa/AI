# frozen_string_literal: true

module Api
  module V1
    # 箱（伝票）のコード形式の表現（Webhook のペイロードで使う）。
    # 識別子は伝票番号で、中身は商品・ロケーション・棚をコードで表す。
    # まとめ出荷の箱では order_number は代表注文、order_numbers に同梱注文をすべて載せ、
    # 明細ごとに所属注文（order_number）も付ける。
    class ShipmentBoxSerializer
      def initialize(box)
        @box = box
      end

      def as_json
        {
          slip_number: @box.slip_number,
          order_number: @box.order.order_number,
          order_numbers: @box.order_numbers,
          delivery_type: @box.delivery_type,
          status: @box.status,
          shipped_at: @box.shipped_at&.utc&.iso8601,
          items: items
        }
      end

      private

      def items
        @box.items.includes(allocation: [ { stock: [ { product_variant: [ :product, :product_registry ] }, { shelf: :location } ] },
                                          { order_line: :order } ]).map do |item|
          stock = item.allocation.stock
          { order_number: item.allocation.order.order_number,
            sku: stock.product_variant.sku, quantity: item.quantity,
            location_code: stock.shelf.location.code, shelf_code: stock.shelf.code }
        end
      end
    end
  end
end
