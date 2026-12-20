# frozen_string_literal: true

module Shipping
  module TruckDispatch
    class ArrivalWindowCalculator
      class InvalidDeliveryDate < StandardError; end
      class InvalidDepartureTime < StandardError; end
      class InvalidRoute < StandardError; end

      DEFAULT_DEPARTURE_TIME = "09:00"
      AVERAGE_SPEED_KMH = 30.0
      SERVICE_TIME = 30.minutes
      INITIAL_DISTANCE_KM = 20.0
      SAME_LOCALITY_DISTANCE_KM = 8.0
      DIFFERENT_LOCALITY_DISTANCE_KM = 25.0
      ROAD_DISTANCE_FACTOR = 1.3

      def self.call(delivery_date:, departure_time: DEFAULT_DEPARTURE_TIME)
        new(delivery_date:, departure_time:).call
      end

      def self.lock_route_boxes(delivery_date:)
        order_ids = Order.where(delivery_date:).order(:id).lock.to_a.map(&:id)
        ShipmentBox.shipped.where(order_id: order_ids)
                    .includes(:order, items: { allocation: { order_line: :order } })
                    .order(:id).lock.to_a
      end

      def initialize(delivery_date:, departure_time:)
        @delivery_date = Date.iso8601(delivery_date.to_s)
        @departure_time = parse_departure_time(departure_time.presence || DEFAULT_DEPARTURE_TIME)
      rescue Date::Error
        raise InvalidDeliveryDate, "配送予定日を選び直してください"
      end

      def call
        Order.transaction do
          boxes = self.class.lock_route_boxes(delivery_date: @delivery_date)
                            .select { |box| box.truck_id.present? }
                            .sort_by { |box| [ box.truck_id, box.visit_order.to_i, box.id ] }
          components = AreaComponent.includes(:area).to_a
          updated_orders = {}

          boxes.group_by(&:truck_id).each_value do |truck_boxes|
            previous_order = nil
            arrival_time = @departure_time
            truck_boxes.group_by(&:visit_order).sort_by { |visit_order, _| visit_order.to_i }
                       .each do |_visit_order, stop_boxes|
              stop_orders = stop_boxes.flat_map(&:member_orders).index_by(&:id).values
              duplicate_orders = stop_orders.select { |order| updated_orders.key?(order.id) }
              raise InvalidRoute, "同じ注文を複数の配送先に割り当てられません" if duplicate_orders.any?

              distance = previous_order ? distance_between(previous_order, stop_orders.first, components) :
                                          INITIAL_DISTANCE_KM
              arrival_time += travel_time(distance)
              window_start_at, window_end_at = arrival_window(arrival_time)
              stop_orders.each do |order|
                order.update!(arrival_window_start_at: window_start_at,
                              arrival_window_end_at: window_end_at)
                updated_orders[order.id] = true
              end
              arrival_time += SERVICE_TIME
              previous_order = stop_orders.first
            end
          end

          updated_orders.size
        end
      end

      private

      def parse_departure_time(value)
        match = /\A([01]\d|2[0-3]):([0-5]\d)\z/.match(value.to_s)
        raise InvalidDepartureTime, "出発時刻を入力してください" unless match

        Time.zone.local(@delivery_date.year, @delivery_date.month, @delivery_date.day,
                        match[1].to_i, match[2].to_i)
      end

      def arrival_window(arrival_time)
        minutes = (arrival_time.hour * 60) + arrival_time.min
        start_at = Time.zone.local(arrival_time.year, arrival_time.month, arrival_time.day,
                                   (minutes / 120) * 2)
        [ start_at, start_at + 2.hours ]
      end

      def distance_between(left, right, components)
        coordinates = [ left, right ].map do |order|
          [ order.recipient_latitude, order.recipient_longitude ]
        end
        return coordinate_distance(*coordinates) if coordinates.flatten.all?(&:present?)

        left_locality = locality_for(left.recipient_address, components)
        right_locality = locality_for(right.recipient_address, components)
        left_locality == right_locality ? SAME_LOCALITY_DISTANCE_KM : DIFFERENT_LOCALITY_DISTANCE_KM
      end

      def coordinate_distance(left, right)
        lat1, lon1 = left.map(&:to_f).map { |value| value * Math::PI / 180 }
        lat2, lon2 = right.map(&:to_f).map { |value| value * Math::PI / 180 }
        latitude_delta = lat2 - lat1
        longitude_delta = lon2 - lon1
        haversine = Math.sin(latitude_delta / 2)**2 +
                    Math.cos(lat1) * Math.cos(lat2) * Math.sin(longitude_delta / 2)**2
        6371 * 2 * Math.atan2(Math.sqrt(haversine), Math.sqrt(1 - haversine)) * ROAD_DISTANCE_FACTOR
      end

      def locality_for(address, components)
        component = components.select { |entry| entry.matches_address?(address) }
                              .max_by { |entry| [ entry.municipality.present? ? 1 : 0, entry.label ] }
        return "#{component.prefecture}#{component.municipality}" if component

        address.to_s[/.*?[市区町村]/] || address.to_s.first(6)
      end

      def travel_time(distance_km)
        distance_km / AVERAGE_SPEED_KMH * 1.hour
      end
    end
  end
end
