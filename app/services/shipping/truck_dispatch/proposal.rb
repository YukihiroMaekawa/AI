# frozen_string_literal: true

module Shipping
  module TruckDispatch
    class Proposal
      def self.call(delivery_date: nil)
        new(delivery_date:).call
      end

      def initialize(delivery_date: nil)
        @requested_date = delivery_date
      end

      def call
        shipped_boxes = ShipmentBox.shipped.joins(:order)
        boxes = shipped_boxes.where(truck_id: nil).order("orders.delivery_date", "orders.id", :sequence)
        dates = shipped_boxes.reorder(nil).distinct.pluck("orders.delivery_date").compact.sort
        selected_date = requested_date(dates)
        daily_boxes = selected_date ? boxes.where(orders: { delivery_date: selected_date })
                                              .includes(order: :warehouse,
                                                        items: { allocation: { stock: { product_variant: :product_registry } } })
                                    : []
        components = AreaComponent.includes(:area).order(:prefecture, :municipality, :id)
        stops = build_stops(daily_boxes, components)
        trucks = Truck.where(status: "active", warehouse_id: stops.map { |stop| stop[:warehouse_id] }.uniq)
                      .ordered
        existing_boxes = ShipmentBox.shipped.where(truck_id: trucks.map(&:id))
                                    .joins(:order).where(orders: { delivery_date: selected_date })
                                    .includes(items: { allocation: { stock: { product_variant: :product_registry } } })
                                    .to_a.group_by(&:truck_id)
        RouteAssigner.call(stops:, trucks:, existing_boxes:)
        ProposalSerializer.new(
          delivery_date: selected_date, available_dates: dates, trucks:, stops:, existing_boxes:
        ).base
      end

      private

      def requested_date(dates)
        parsed = Date.iso8601(@requested_date.to_s)
        dates.include?(parsed) ? parsed : dates.first
      rescue Date::Error
        dates.first
      end

      def build_stops(boxes, components)
        boxes.group_by { |box| [ box.order.warehouse_id, normalized(box.order.recipient_address) ] }
             .sort_by { |(_warehouse_id, address), _group| address }
             .each_with_index.map do |((warehouse_id, _key), group), index|
          order = group.first.order
          component = best_component(order.recipient_address, components)
          {
            id: index + 1,
            warehouse_id: warehouse_id,
            warehouse_label: order.warehouse.label,
            truck_id: nil,
            visit_order: nil,
            recipient_name: order.recipient_name,
            address: order.recipient_address,
            locality: component&.label || "住所エリア未登録",
            boxes: group.sort_by(&:sequence).map do |box|
              { id: box.id, slip_number: box.slip_number, packaging_size: box.packaging_size,
                order_numbers_label: box.order_numbers.join("、") }
            end,
            dispatchable: group.all?(&:packaging_size),
            load: group.sum { |box| box.packaging_size || 0 }
          }
        end
      end

      def best_component(address, components)
        matches = components.select { |component| component.matches_address?(address) }
        matches.max_by { |component| [ component.municipality.present? ? 1 : 0, component.label ] }
      end

      def normalized(value)
        value.to_s.delete(" \t\r\n　")
      end
    end
  end
end
