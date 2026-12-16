# frozen_string_literal: true

module Api
  module V1
    # 入庫予定APIのレスポンス形式（識別子は入庫予定番号、
    # 仕入先・倉庫・明細の商品・入庫棚はコード形式）。
    # 画面用の InboundScheduleSerializer（ラベル形式）とは別に、
    # API の契約として独立させる。
    class InboundScheduleSerializer
      def initialize(schedule)
        @schedule = schedule
      end

      def as_json
        {
          schedule_number: @schedule.schedule_number,
          status: @schedule.status,
          supplier_code: @schedule.supplier.code,
          supplier_name: @schedule.supplier.name,
          warehouse_code: @schedule.warehouse.code,
          scheduled_date: @schedule.scheduled_date&.iso8601,
          lines: @schedule.inbound_schedule_lines.map do |line|
            { sku: line.product_variant.sku, product_name: line.product_variant.product_name,
              quantity: line.quantity,
              location_code: line.shelf&.location&.code,
              shelf_code: line.shelf&.code,
              expiry_date: line.expiry_date&.iso8601,
              received_at: line.received_at&.utc&.iso8601 }
          end
        }
      end
    end
  end
end
