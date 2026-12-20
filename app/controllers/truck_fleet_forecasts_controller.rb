# frozen_string_literal: true

class TruckFleetForecastsController < ApplicationController
  def index
    report = Reports::TruckFleetForecast.call(period_days: params[:period_days])
    render inertia: "truck_fleet_forecasts/index", props: {
      period_days: report.period_days,
      period_options: Reports::DemandForecast::PERIOD_OPTIONS,
      history_from: report.history_from.iso8601,
      history_to: report.history_to.iso8601,
      areas: report.areas.map { |row| serialize_area(row) },
      warehouses: report.warehouses.map { |row| serialize_warehouse(row) },
      transfers: report.transfers.map { |transfer| serialize_transfer(transfer) }
    }
  end

  def transfer
    truck = Trucks::TransferWarehouse.call(
      truck_id: params[:truck_id],
      target_warehouse_id: params[:target_warehouse_id],
      period_days: params[:period_days]
    )
    redirect_to truck_fleet_forecast_path(period_days: forecast_period_days),
                notice: "#{truck.vehicle_number} の所属倉庫を変更しました"
  rescue Trucks::TransferWarehouse::InvalidTransfer => e
    redirect_to truck_fleet_forecast_path(period_days: forecast_period_days), alert: e.message
  end

  private

  def forecast_period_days
    Reports::DemandForecast.normalize_period_days(params[:period_days])
  end

  def serialize_area(row)
    {
      area_id: row.area_id,
      area_name: row.area_name,
      warehouse_id: row.warehouse_id,
      warehouse_label: row.warehouse_label,
      forecast_orders: row.forecast_orders,
      boxes_by_size: row.boxes_by_size.transform_keys(&:to_s),
      daily_load: row.daily_load,
      required_trucks: row.required_trucks,
      active_trucks: row.active_trucks,
      shortage: row.shortage,
      surplus: row.surplus
    }
  end

  def serialize_warehouse(row)
    {
      warehouse_id: row.warehouse_id,
      warehouse_label: row.warehouse_label,
      boxes_by_size: row.boxes_by_size.transform_keys(&:to_s),
      daily_load: row.daily_load,
      required_trucks: row.required_trucks,
      active_trucks: row.active_trucks,
      shortage: row.shortage,
      surplus: row.surplus
    }
  end

  def serialize_transfer(transfer)
    {
      truck_id: transfer.truck_id,
      vehicle_number: transfer.vehicle_number,
      from_warehouse_id: transfer.from_warehouse_id,
      from_warehouse_label: transfer.from_warehouse_label,
      to_warehouse_id: transfer.to_warehouse_id,
      to_warehouse_label: transfer.to_warehouse_label
    }
  end
end
