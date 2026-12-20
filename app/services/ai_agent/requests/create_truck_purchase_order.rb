# frozen_string_literal: true

class AiAgent::Requests::CreateTruckPurchaseOrder
  def self.call(request)
    raise AiAgent::Requests::InvalidRequest, "申請対象がトラック購入発注と一致しません" unless
      request.action_type == AiAgent::TruckPurchaseRequestGenerator::ACTION_TYPE &&
      request.source_type == "Warehouse"

    warehouse = Warehouse.find(request.source_id)
    payload = request.payload
    quantity = Integer(payload.fetch("quantity"))
    period_days = Reports::DemandForecast.normalize_period_days(payload["period_days"])
    desired_delivery_on = Date.iso8601(payload.fetch("desired_delivery_on"))
    vehicle_type = payload.fetch("vehicle_type")

    purchase_order = TruckPurchaseOrder.transaction do
      warehouse.with_lock do
        Truck.order(:id).lock.load
        forecast = Reports::TruckFleetForecast.call(period_days:)
        row = forecast.warehouses.find { |entry| entry.warehouse_id == warehouse.id }
        raise AiAgent::Requests::InvalidRequest, "倉庫のトラック不足は解消済みです" unless row

        transfer_count = forecast.transfers.count { |transfer|
          transfer.to_warehouse_id == warehouse.id
        }
        ordered_count = TruckPurchaseOrder.ordered.where(warehouse:).sum(:quantity)
        remaining_shortage = row.shortage.to_i - transfer_count - ordered_count
        raise AiAgent::Requests::InvalidRequest, "トラック不足は解消済みです" if
          remaining_shortage < quantity

        reference_truck = Truck.order(capacity: :desc, vehicle_number: :asc).first
        unless reference_truck&.vehicle_type == vehicle_type
          raise AiAgent::Requests::InvalidRequest, "購入する車種が最新の予測と一致しません"
        end

        TruckPurchaseOrder.create!(
          ai_agent_request: request,
          warehouse: warehouse,
          vehicle_type: vehicle_type,
          quantity: quantity,
          desired_delivery_on: desired_delivery_on,
          reason: request.body
        )
      end
    end
    { record_type: "TruckPurchaseOrder", record_id: purchase_order.id }
  rescue ArgumentError, KeyError, Date::Error
    raise AiAgent::Requests::InvalidRequest, "トラック購入申請の内容を確認してください"
  end
end
