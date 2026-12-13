# frozen_string_literal: true

module Api
  module V1
    # 返品記録のコード形式の表現（Webhook のペイロードで使う）。
    # 対象の箱は伝票番号、返品理由は理由コードで表す。
    # まとめ出荷の箱では order_numbers に同梱注文をすべて載せる。
    class ShipmentReturnSerializer
      def initialize(shipment_return)
        @shipment_return = shipment_return
      end

      def as_json
        box = @shipment_return.shipment_box
        {
          slip_number: box.slip_number,
          order_numbers: box.member_orders.map(&:order_number),
          return_reason_code: @shipment_return.return_reason.code,
          return_reason_name: @shipment_return.return_reason.name,
          restocked: @shipment_return.restocked?,
          restocked_at: @shipment_return.restocked_at&.utc&.iso8601,
          registered_at: @shipment_return.created_at&.utc&.iso8601
        }
      end
    end
  end
end
