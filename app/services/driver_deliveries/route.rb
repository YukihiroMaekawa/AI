# frozen_string_literal: true

module DriverDeliveries
  class Route
    def self.call(driver_session:)
      new(driver_session:).call
    end

    def initialize(driver_session:)
      @driver_session = driver_session
    end

    def call
      boxes.group_by(&:visit_order).map do |visit_order, stop_boxes|
        orders = stop_boxes.flat_map(&:member_orders).uniq(&:id)
        coordinates = orders.map { |order| [ order.recipient_latitude, order.recipient_longitude ] }.uniq
        latitude, longitude = coordinates.one? ? coordinates.first : [ nil, nil ]
        {
          visit_order: visit_order,
          recipient_name: orders.first.recipient_name,
          address: orders.first.recipient_address,
          latitude: latitude,
          longitude: longitude,
          box_count: stop_boxes.size,
          delivery_time: delivery_time(orders),
          completed: stop_boxes.all?(&:delivered_at)
        }
      end
    end

    private

    def boxes
      ShipmentBox.shipped.joins(:order)
                 .includes(:order, items: { allocation: { order_line: :order } })
                 .where(truck_id: @driver_session.vehicle_terminal.truck_id,
                        orders: { delivery_date: Date.current })
                 .order(:visit_order, :id)
    end

    def delivery_time(orders)
      orders.map(&:delivery_time_slot).uniq.map do |slot|
        slot ? Order::DELIVERY_TIME_SLOTS.fetch(slot) : "指定なし"
      end.join(" / ")
    end
  end
end
