# frozen_string_literal: true

class Trucks::TransferWarehouse
  class InvalidTransfer < StandardError; end

  def self.call(truck_id:, target_warehouse_id:, period_days:, today: Time.zone.today)
    new(truck_id:, target_warehouse_id:, period_days:, today:).call
  end

  def initialize(truck_id:, target_warehouse_id:, period_days:, today:)
    @truck_id = positive_id(truck_id)
    @target_warehouse_id = positive_id(target_warehouse_id)
    @period_days = Reports::DemandForecast.normalize_period_days(period_days)
    @today = today
  rescue ArgumentError, TypeError
    raise InvalidTransfer, "トラックまたは倉庫を選び直してください"
  end

  def call
    Truck.transaction do
      Truck.order(:id).lock.load
      truck = Truck.lock.find_by(id: @truck_id)
      target = Warehouse.lock.find_by(id: @target_warehouse_id)
      raise InvalidTransfer, "対象のトラックが見つかりません。画面を更新してください" unless truck
      raise InvalidTransfer, "移動先の倉庫が見つかりません。画面を更新してください" unless target
      raise InvalidTransfer, "所属先と同じ倉庫は選べません" if truck.warehouse_id == target.id

      proposal = Reports::TruckFleetForecast.call(period_days: @period_days, today: @today)
                                             .transfers.find do |transfer|
        transfer.truck_id == truck.id && transfer.to_warehouse_id == target.id
      end
      raise InvalidTransfer, "過不足の提案が変わりました。画面を更新してください" unless proposal

      truck.update!(warehouse: target)
      truck
    end
  end

  private

  def positive_id(value)
    id = Integer(value)
    raise ArgumentError unless id.positive?

    id
  end
end
