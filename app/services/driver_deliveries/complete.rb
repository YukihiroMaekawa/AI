# frozen_string_literal: true

module DriverDeliveries
  class Complete
    def self.call(driver_session:, visit_order:)
      new(driver_session:, visit_order:).call
    end

    def initialize(driver_session:, visit_order:)
      @driver_session = driver_session
      @visit_order = visit_order
    end

    def call
      completed = false
      ShipmentBox.transaction do
        route_boxes = route_boxes_scope.lock.to_a
        stop_boxes = route_boxes.select { |box| box.visit_order == @visit_order }
        next if stop_boxes.empty?

        if stop_boxes.all?(&:delivered_at)
          completed = true
          next
        end

        next_visit_order = route_boxes.group_by(&:visit_order).find do |_visit_order, boxes|
          boxes.any? { |box| box.delivered_at.nil? }
        end&.first
        next unless next_visit_order == @visit_order

        delivered_at = Time.current
        stop_boxes.each { |box| box.update!(delivered_at: delivered_at) unless box.delivered_at }
        completed = true
      end
      completed
    end

    private

    def route_boxes_scope
      ShipmentBox.shipped.joins(:order)
                 .where(truck_id: @driver_session.vehicle_terminal.truck_id,
                        orders: { delivery_date: Date.current })
                 .order(:visit_order, :id)
    end
  end
end
