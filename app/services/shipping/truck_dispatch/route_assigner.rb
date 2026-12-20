# frozen_string_literal: true

module Shipping
  module TruckDispatch
    class RouteAssigner
      def self.call(stops:, trucks:, existing_boxes:, existing_order_stops: {})
        new(stops:, trucks:, existing_boxes:, existing_order_stops:).call
      end

      def initialize(stops:, trucks:, existing_boxes:, existing_order_stops:)
        @stops = stops
        @trucks = trucks
        @existing_boxes = existing_boxes
        @existing_order_stops = existing_order_stops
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

            route = assign_existing_stops(pending, truck, used)
            used += route.sum { |stop| stop[:load] }
            route.sort_by! { |stop| stop[:visit_order] }
            while (stop = nearest_fitting_stop(pending, route.last, truck.capacity - used, truck))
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

      def assign_existing_stops(pending, truck, used)
        pending.select do |stop|
          existing_stop = existing_stop_for(stop)
          next unless existing_stop && existing_stop[:truck_id] == truck.id
          next unless stop[:dispatchable] && stop[:load] <= truck.capacity - used

          stop[:truck_id] = truck.id
          stop[:visit_order] = existing_stop[:visit_order]
          used += stop[:load]
          true
        end.tap { |stops| stops.each { |stop| pending.delete(stop) } }
      end

      def nearest_fitting_stop(stops, previous, remaining_capacity, truck)
        candidates = stops.select do |stop|
          fixed_stops = Array(stop[:order_ids]).filter_map do |order_id|
            @existing_order_stops[order_id]
          end.uniq
          stop[:dispatchable] && stop[:load] <= remaining_capacity && fixed_stops.size <= 1 &&
            fixed_stops.all? do |fixed_stop|
              fixed_stop[:truck_id] == truck.id && fixed_stop[:visit_order].present?
            end
        end
        return candidates.first unless previous

        candidates.min_by do |stop|
          [ locality_distance(previous[:locality], stop[:locality]), stop[:address] ]
        end
      end

      def existing_stop_for(stop)
        existing_stops = Array(stop[:order_ids]).filter_map do |order_id|
          @existing_order_stops[order_id]
        end.uniq
        existing_stops.one? && existing_stops.first[:visit_order].present? ? existing_stops.first : nil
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
