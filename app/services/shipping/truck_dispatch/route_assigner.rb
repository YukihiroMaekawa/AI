# frozen_string_literal: true

module Shipping
  module TruckDispatch
    class RouteAssigner
      def self.call(stops:, trucks:, existing_boxes:)
        new(stops:, trucks:, existing_boxes:).call
      end

      def initialize(stops:, trucks:, existing_boxes:)
        @stops = stops
        @trucks = trucks
        @existing_boxes = existing_boxes
      end

      def call
        @stops.group_by { |stop| stop[:warehouse_id] }.each do |warehouse_id, warehouse_stops|
          pending = warehouse_stops.sort_by { |stop| [ stop[:locality], stop[:address] ] }
          warehouse_trucks = @trucks.select { |truck| truck.warehouse_id == warehouse_id }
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

      private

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
    end
  end
end
