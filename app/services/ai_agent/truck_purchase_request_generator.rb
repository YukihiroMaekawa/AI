# frozen_string_literal: true

# 需要予測で移動提案を考慮しても残る倉庫不足だけを購入申請する。
require "set"

class AiAgent::TruckPurchaseRequestGenerator
  FORECAST_PERIOD_DAYS = 30
  ACTION_TYPE = "truck_purchase_order"

  def self.call(on: Date.current)
    new(on:).call
  end

  def initialize(on:)
    @on = on
  end

  def call
    reference_truck = Truck.order(capacity: :desc, vehicle_number: :asc).first
    return unless reference_truck

    forecast = Reports::TruckFleetForecast.call(period_days: FORECAST_PERIOD_DAYS, today: @on)
    transfers_by_warehouse = forecast.transfers.group_by(&:to_warehouse_id)
    ordered_by_warehouse = TruckPurchaseOrder.ordered.group(:warehouse_id).sum(:quantity)
    pending_warehouse_ids = AiAgentRequest.where(
      action_type: ACTION_TYPE, source_type: "Warehouse", status: "pending"
    ).pluck(:source_id).to_set

    forecast.warehouses.each do |row|
      quantity = uncovered_shortage(row, transfers_by_warehouse, ordered_by_warehouse)
      next unless quantity.positive?
      next if pending_warehouse_ids.include?(row.warehouse_id)

      create_request(row, reference_truck, quantity, transfers_by_warehouse, ordered_by_warehouse)
    end
  end

  private

  def uncovered_shortage(row, transfers_by_warehouse, ordered_by_warehouse)
    row.shortage.to_i - transfers_by_warehouse.fetch(row.warehouse_id, []).size -
      ordered_by_warehouse.fetch(row.warehouse_id, 0)
  end

  def create_request(row, reference_truck, quantity, transfers_by_warehouse, ordered_by_warehouse)
    warehouse = Warehouse.find(row.warehouse_id)
    transfer_count = transfers_by_warehouse.fetch(row.warehouse_id, []).size
    ordered_count = ordered_by_warehouse.fetch(row.warehouse_id, 0)
    desired_delivery_on = @on + FORECAST_PERIOD_DAYS.days
    reason = "30日間のトラック過不足予測で必要#{row.required_trucks}台に対して稼働車両は" \
             "#{row.active_trucks}台です。倉庫間移動提案#{transfer_count}台、発注済み#{ordered_count}台を" \
             "考慮しても#{quantity}台不足するため、追加購入を申請します。"

    AiAgentRequest.create_or_find_by!(
      action_type: ACTION_TYPE,
      source_type: "Warehouse",
      source_id: warehouse.id,
      detected_on: @on
    ) do |request|
      request.title = "#{warehouse.label}のトラック購入申請"
      request.body = "車種: #{reference_truck.vehicle_type}\n台数: #{quantity}台\n" \
                     "所属倉庫: #{warehouse.label}\n希望納車時期: #{desired_delivery_on.iso8601}\n" \
                     "理由: #{reason}"
      request.payload = {
        vehicle_type: reference_truck.vehicle_type,
        quantity: quantity,
        warehouse_id: warehouse.id,
        desired_delivery_on: desired_delivery_on.iso8601,
        period_days: FORECAST_PERIOD_DAYS,
        required_trucks: row.required_trucks,
        active_trucks: row.active_trucks,
        transfer_trucks: transfer_count,
        ordered_trucks: ordered_count
      }
      request.status = "pending"
    end
  end
end
