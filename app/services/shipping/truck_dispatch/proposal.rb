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
        @selected_date = selected_date
        daily_boxes = selected_date ? boxes.where(orders: { delivery_date: selected_date })
                                              .includes(order: :warehouse,
                                                        items: { allocation: { stock: { product_variant: :product_registry } } })
                                    : []
        components = AreaComponent.includes(:area).order(:prefecture, :municipality, :id)
        stops = build_stops(daily_boxes, components)
        trucks = Truck.where(status: "active", warehouse_id: stops.map { |stop| stop[:warehouse_id] }.uniq)
                      .ordered
        @existing_boxes = ShipmentBox.shipped.where(truck_id: trucks.map(&:id))
                                    .joins(:order).where(orders: { delivery_date: selected_date })
                                    .includes(items: { allocation: { stock: { product_variant: :product_registry } } })
                                    .to_a.group_by(&:truck_id)
        assign_stops(stops, trucks)

        {
          delivery_date: selected_date&.iso8601,
          available_dates: dates.map(&:iso8601),
          trucks: trucks.map { |truck| serialize_truck(truck, stops) },
          stops: stops.sort_by { |stop| [ stop[:warehouse_label], stop[:truck_id] || Float::INFINITY,
                                         stop[:visit_order] || Float::INFINITY, stop[:address] ] }
        }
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

      def assign_stops(stops, trucks)
        stops.group_by { |stop| stop[:warehouse_id] }.each do |warehouse_id, warehouse_stops|
          pending = warehouse_stops.sort_by { |stop| [ stop[:locality], stop[:address] ] }
          warehouse_trucks = trucks.select { |truck| truck.warehouse_id == warehouse_id }
                                   .sort_by { |truck| [ -truck.capacity, truck.vehicle_number ] }
          warehouse_trucks.each do |truck|
            prior_boxes = @existing_boxes.fetch(truck.id, [])
            used = prior_boxes.sum { |box| box.packaging_size || truck.capacity }
            visit_order = prior_boxes.filter_map(&:visit_order).max || 0
            next if used >= truck.capacity

            route = []
            while (stop = nearest_fitting_stop(pending, route.last, truck.capacity - used))
              pending.delete(stop)
              route << stop
              used += stop[:load]
              visit_order += 1
              stop[:truck_id] = truck.id
              stop[:visit_order] = visit_order
            end
          end
        end
      end

      def nearest_fitting_stop(stops, previous, remaining_capacity)
        candidates = stops.select { |stop| stop[:dispatchable] && stop[:load] <= remaining_capacity }
        return candidates.first unless previous

        candidates.min_by do |stop|
          [ locality_distance(previous[:locality], stop[:locality]), stop[:address] ]
        end
      end

      def locality_distance(left, right)
        left_chars = normalized(left).each_char.to_a
        right_chars = normalized(right).each_char.to_a
        common_prefix = left_chars.zip(right_chars).take_while { |a, b| a == b }.length
        left_chars.length + right_chars.length - (common_prefix * 2)
      end

      def normalized(value)
        value.to_s.delete(" \t\r\n　")
      end

      def serialize_truck(truck, stops)
        assigned = stops.select { |stop| stop[:truck_id] == truck.id }
        prior_boxes = @existing_boxes.fetch(truck.id, [])
        prior_load = prior_boxes.sum { |box| box.packaging_size || truck.capacity }
        {
          id: truck.id,
          label: truck.label,
          vehicle_number: truck.vehicle_number,
          warehouse_id: truck.warehouse_id,
          warehouse_label: truck.warehouse.label,
          capacity: truck.capacity.to_f,
          last_visit_order: prior_boxes.filter_map(&:visit_order).max || 0,
          load: prior_load + assigned.sum { |stop| stop[:load] }
        }
      end
    end
  end
end
