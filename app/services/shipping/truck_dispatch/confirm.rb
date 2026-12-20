# frozen_string_literal: true

module Shipping
  module TruckDispatch
    class Confirm
      class InvalidAssignment < StandardError; end

      def self.call(delivery_date:, assignments:, departure_time: ArrivalWindowCalculator::DEFAULT_DEPARTURE_TIME)
        new(delivery_date:, assignments:, departure_time:).call
      end

      def initialize(delivery_date:, assignments:, departure_time:)
        @delivery_date = Date.iso8601(delivery_date.to_s)
        @departure_time = departure_time.presence || ArrivalWindowCalculator::DEFAULT_DEPARTURE_TIME
        @assignments = Array(assignments).map { |assignment| self.class.normalize(assignment) }
      rescue Date::Error
        raise InvalidAssignment, "配送予定日を選び直してください"
      end

      def call
        raise InvalidAssignment, "配車する箱を選択してください" if @assignments.empty?
        raise InvalidAssignment, "箱の指定が重複しています" unless unique_box_ids?

        ShipmentBox.transaction do
          ArrivalWindowCalculator.lock_route_boxes(delivery_date: @delivery_date)
          boxes = ShipmentBox.where(id: @assignments.map { |assignment| assignment[:box_id] })
                             .order(:id).lock.includes(:order, items: { allocation: [
                               { stock: { product_variant: :product_registry } },
                               { order_line: :order }
                             ] })
                             .to_a
          trucks = Truck.where(id: @assignments.map { |assignment| assignment[:truck_id] }.uniq)
                        .order(:id).lock.index_by(&:id)
          validate_records(boxes, trucks)
          validate_order_trucks(boxes)
          validate_capacity(boxes, trucks)
          count = persist_assignments(boxes)
          ArrivalWindowCalculator.call(delivery_date: @delivery_date, departure_time: @departure_time)
          count
        end
      end

      private

      def self.normalize(assignment)
        attributes = assignment.to_h.symbolize_keys
        {
          box_id: Integer(attributes.fetch(:box_id)),
          truck_id: Integer(attributes.fetch(:truck_id)),
          visit_order: Integer(attributes.fetch(:visit_order))
        }
      rescue ArgumentError, KeyError, TypeError
        raise InvalidAssignment, "配車内容を確認してください"
      end

      def unique_box_ids?
        @assignments.map { |assignment| assignment[:box_id] }.uniq.size == @assignments.size
      end

      def validate_records(boxes, trucks)
        raise InvalidAssignment, "対象の箱が見つかりません。画面を更新してください" unless
          boxes.size == @assignments.size

        assignments_by_box = @assignments.index_by { |assignment| assignment[:box_id] }
        boxes.each do |box|
          assignment = assignments_by_box.fetch(box.id)
          truck = trucks[assignment[:truck_id]]
          raise InvalidAssignment, "出庫済みで未配車の箱のみ割り当てできます" unless
            box.shipped? && box.truck_id.nil? && box.order.delivery_date == @delivery_date
          raise InvalidAssignment, "稼働中のトラックを選択してください" unless
            truck&.status == "active"
          raise InvalidAssignment, "箱の倉庫とトラックの倉庫が一致しません" unless
            truck.warehouse_id == box.order.warehouse_id
          raise InvalidAssignment, "訪問順を確認してください" unless assignment[:visit_order].positive?
        end
        validate_stop_orders(boxes, assignments_by_box)
      end

      def validate_stop_orders(boxes, assignments_by_box)
        stop_groups = boxes.group_by do |box|
          assignment = assignments_by_box.fetch(box.id)
          [ assignment[:truck_id], assignment[:visit_order] ]
        end
        stop_groups.each do |(truck_id, visit_order), stop_boxes|
          addresses = stop_boxes.map { |box| normalized(box.order.recipient_address) }.uniq
          raise InvalidAssignment, "同じ訪問順には同じ配送先を指定してください" if addresses.size > 1
        end
        trucks = boxes.map { |box| assignments_by_box.fetch(box.id)[:truck_id] }.uniq
        trucks.each do |truck_id|
          latest_order = ShipmentBox.shipped.where(truck_id: truck_id)
                                    .joins(:order).where(orders: { delivery_date: @delivery_date })
                                    .maximum(:visit_order).to_i
          next if stop_groups.all? do |(assigned_truck_id, visit_order), stop_boxes|
            assigned_truck_id != truck_id || visit_order > latest_order ||
              existing_stop_matches?(truck_id, visit_order, stop_boxes)
          end

          raise InvalidAssignment, "訪問順を更新してから確定してください"
        end
      end

      def existing_stop_matches?(truck_id, visit_order, boxes)
        existing_boxes = ShipmentBox.shipped.where(truck_id:, visit_order:)
                                    .joins(:order).where(orders: { delivery_date: @delivery_date })
                                    .includes(:order).to_a
        return false if existing_boxes.empty?

        addresses = (existing_boxes + boxes).map { |box| normalized(box.order.recipient_address) }.uniq
        addresses.one?
      end

      def validate_order_trucks(boxes)
        order_ids = boxes.flat_map(&:member_orders).map(&:id).uniq
        assignments_by_box = @assignments.index_by { |assignment| assignment[:box_id] }
        orders = Order.where(id: order_ids).order(:id)
                      .includes(shipment_boxes: { items: { allocation: { order_line: :order } } })
                      .lock.to_a

        orders.each do |order|
          order_boxes = (order.shipment_boxes.to_a + boxes.select do |box|
            box.member_orders.any? { |member_order| member_order.id == order.id }
          end).uniq.select do |box|
            box.shipped? && (assignments_by_box.key?(box.id) || box.truck_id.present?)
          end
          truck_ids = order_boxes.map do |box|
            assignments_by_box[box.id]&.fetch(:truck_id) || box.truck_id
          end
          visit_orders = order_boxes.map do |box|
            assignments_by_box[box.id]&.fetch(:visit_order) || box.visit_order
          end
          next if truck_ids.none?(&:nil?) && truck_ids.uniq.one? &&
                  visit_orders.none?(&:nil?) && visit_orders.uniq.one?

          raise InvalidAssignment, "同じ注文の箱は同じトラック・訪問順に割り当ててください"
        end
      end

      def validate_capacity(boxes, trucks)
        totals = boxes.group_by { |box| assignments_for(box)[:truck_id] }
                      .transform_values { |truck_boxes| truck_boxes.sum { |box| box_packaging_size(box) } }
        totals.each do |truck_id, new_load|
          truck = trucks.fetch(truck_id)
          prior_load = ShipmentBox.shipped.where(truck_id: truck_id)
                                  .joins(:order).where(orders: { delivery_date: @delivery_date })
                                  .includes(items: { allocation: { stock: { product_variant: :product_registry } } })
                                  .sum { |box| box_packaging_size(box) }
          raise InvalidAssignment, "トラックの積載量を超えています" if prior_load + new_load > truck.capacity
        end
      end

      def persist_assignments(boxes)
        assignments_by_box = @assignments.index_by { |assignment| assignment[:box_id] }
        boxes.each do |box|
          assignment = assignments_by_box.fetch(box.id)
          box.update!(truck_id: assignment[:truck_id], visit_order: assignment[:visit_order])
        end
        boxes.size
      end

      def assignments_for(box)
        @assignments.find { |assignment| assignment[:box_id] == box.id }
      end

      def box_packaging_size(box)
        box.packaging_size || raise(InvalidAssignment, "箱の梱包サイズ区分を判定できません")
      end

      def normalized(value)
        value.to_s.delete(" \t\r\n　")
      end
    end
  end
end
