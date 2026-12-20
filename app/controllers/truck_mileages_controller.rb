# frozen_string_literal: true

class TruckMileagesController < ApplicationController
  def index
    month = parse_month(params[:month]) || Date.current.beginning_of_month
    month_end = month.end_of_month
    trucks = truck_options
    entries = TruckMileageEntry.includes(:truck)
                               .where(mileage_date: month..month_end)
                               .order(mileage_date: :desc, id: :desc)
    distance_entries = entries.where.not(entry_type: "initial").unscope(:order)
    totals = distance_entries.group(:truck_id).sum(:distance_km)
    daily_totals = distance_entries.group(:truck_id, :mileage_date).sum(:distance_km)

    render inertia: "truck_mileages/index", props: {
      trucks: trucks,
      entries: entries.map { |entry| serialize_entry(entry) },
      monthly_mileages: trucks.map do |truck|
        truck.merge(monthly_distance_km: (totals[truck[:id]] || 0).to_f)
      end,
      daily_mileages: daily_totals.map do |(truck_id, mileage_date), distance|
        { truck_id: truck_id, mileage_date: mileage_date.iso8601, distance_km: distance.to_f }
      end,
      today: Date.current.iso8601,
      filters: { month: month.strftime("%Y-%m"), truck_id: params[:truck_id].to_s }
    }
  end

  def initialize_mileage
    truck = Truck.find(params[:truck_id])
    TruckMileages::Initialize.call(truck: truck, distance_km: initial_params[:distance_km])
    redirect_to truck_mileages_path(truck_id: truck.id), notice: "初期走行距離を登録しました"
  rescue ActiveRecord::RecordInvalid => error
    redirect_to truck_mileages_path, inertia: { errors: error.record.errors.to_hash(true) }
  end

  def adjust
    truck = Truck.find(params[:truck_id])
    TruckMileages::Adjust.call(
      truck: truck,
      mileage_date: Date.iso8601(adjustment_params[:mileage_date]),
      distance_km: adjustment_params[:distance_km],
      note: adjustment_params[:note]
    )
    redirect_to truck_mileages_path, notice: "走行距離を補正しました"
  rescue ActiveRecord::RecordInvalid => error
    redirect_to truck_mileages_path, inertia: { errors: error.record.errors.to_hash(true) }
  rescue Date::Error, TypeError
    redirect_to truck_mileages_path, inertia: { errors: { mileage_date: "日付を入力してください" } }
  end

  def synchronize
    truck = Truck.find(params[:truck_id])
    TruckMileages::Synchronize.call(
      truck: truck,
      mileage_date: Date.iso8601(params.require(:mileage_date))
    )
    redirect_to truck_mileages_path, notice: "位置情報から走行距離を反映しました"
  rescue ActiveRecord::RecordInvalid => error
    redirect_to truck_mileages_path, inertia: { errors: error.record.errors.to_hash(true) }
  rescue Date::Error, ActionController::ParameterMissing
    redirect_to truck_mileages_path, inertia: { errors: { mileage_date: "日付を入力してください" } }
  rescue TruckMileages::Synchronize::HistoryUnavailable
    redirect_to truck_mileages_path, inertia: {
      errors: { base: "走行履歴を取得できません。位置情報履歴の設定を確認してください" }
    }
  rescue TruckMileages::Synchronize::InsufficientHistory
    redirect_to truck_mileages_path, inertia: {
      errors: { base: "指定日の位置情報が不足しているため走行距離を算出できません" }
    }
  rescue TruckTracking::History::Error => error
    Rails.logger.error("トラックの走行履歴を取得できませんでした: #{error.message}")
    redirect_to truck_mileages_path, inertia: { errors: { base: "位置情報履歴を取得できませんでした" } }
  end

  private

  def parse_month(value)
    Date.strptime(value, "%Y-%m").beginning_of_month if value.present?
  rescue Date::Error
    nil
  end

  def truck_options
    trucks = Truck.ordered.to_a
    entries = TruckMileageEntry.where(truck_id: trucks.map(&:id))
    totals = entries.group(:truck_id).sum(:distance_km)
    initialized_ids = entries.where(entry_type: "initial").distinct.pluck(:truck_id)

    trucks.map do |truck|
      {
        id: truck.id,
        vehicle_number: truck.vehicle_number,
        cumulative_mileage_km: (totals[truck.id] || 0).to_f,
        initialized: initialized_ids.include?(truck.id)
      }
    end
  end

  def serialize_entry(entry)
    {
      id: entry.id,
      truck_id: entry.truck_id,
      vehicle_number: entry.truck.vehicle_number,
      mileage_date: entry.mileage_date.iso8601,
      entry_type: entry.entry_type,
      entry_type_label: {
        "initial" => "初期値",
        "tracking" => "位置情報",
        "adjustment" => "手動補正"
      }.fetch(entry.entry_type),
      distance_km: entry.distance_km.to_f,
      note: entry.note
    }
  end

  def initial_params
    params.permit(:truck_id, :distance_km)
  end

  def adjustment_params
    params.permit(:truck_id, :mileage_date, :distance_km, :note)
  end
end
