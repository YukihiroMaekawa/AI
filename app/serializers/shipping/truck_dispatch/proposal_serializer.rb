# frozen_string_literal: true

module Shipping
  module TruckDispatch
    class ProposalSerializer
      def initialize(delivery_date:, available_dates:, trucks:, stops:, existing_boxes:)
        @delivery_date = delivery_date
        @available_dates = available_dates
        @trucks = trucks
        @stops = stops
        @existing_boxes = existing_boxes
      end

      def base
        {
          delivery_date: @delivery_date&.iso8601,
          departure_time: ArrivalWindowCalculator::DEFAULT_DEPARTURE_TIME,
          available_dates: @available_dates.map(&:iso8601),
          trucks: @trucks.map { |truck| serialize_truck(truck) },
          stops: @stops.sort_by { |stop| [ stop[:warehouse_label], stop[:truck_id] || Float::INFINITY,
                                           stop[:visit_order] || Float::INFINITY, stop[:address] ] }
                       .map { |stop| stop.except(:order_ids) }
        }
      end

      private

      def serialize_truck(truck)
        assigned = @stops.select { |stop| stop[:truck_id] == truck.id }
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
