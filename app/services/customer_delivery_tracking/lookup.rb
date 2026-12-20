# frozen_string_literal: true

module CustomerDeliveryTracking
  class Lookup
    def self.call(order_number:)
      new(order_number:).call
    end

    def initialize(order_number:)
      @order_number = order_number
    end

    def call
      order = Order.find_by(order_number: @order_number)
      return { found: false } unless order

      boxes = order.shipment_boxes.includes(:truck).to_a
      shipped_boxes = boxes.select(&:shipped_or_returned?)
      active_boxes = shipped_boxes.reject(&:delivered_at)
      locations = current_locations(active_boxes)

      {
        found: true,
        order_number: order.order_number,
        arrival_window: order.arrival_window_label,
        delivery_status: delivery_status(boxes, shipped_boxes, active_boxes),
        locations: locations
      }
    end

    private

    def current_locations(boxes)
      truck_ids = boxes.filter_map(&:truck_id).uniq
      return [] if truck_ids.empty?

      TruckTracking::CurrentLocations.call(truck_ids: truck_ids).values.compact
    rescue Redis::BaseError
      []
    end

    def delivery_status(boxes, shipped_boxes, active_boxes)
      return "未出庫" if shipped_boxes.empty?
      return "配達完了" if boxes.all?(&:delivered_at)
      return "配送中" if active_boxes.any?(&:truck_id)

      "出庫済み"
    end
  end
end
