# frozen_string_literal: true

class TruckTrackingController < ApplicationController
  DEFAULT_HISTORY_RANGE = 24.hours

  def index
    now = Time.current
    filters, from, to, history_error = history_filters(now)
    selected_truck = find_selected_truck(filters[:truck_id])
    history_error ||= "選択したトラックが見つかりません" if
      filters[:truck_id].present? && !selected_truck
    history = load_history(selected_truck, from, to, history_error)
    history_error ||= "軌跡を取得できませんでした。DynamoDBの設定を確認してください。" if
      @history_failed

    render inertia: "truck_tracking/index", props: {
      trucks: TruckTracking::Dashboard.call,
      history: history,
      filters: filters,
      selected_truck_id: selected_truck&.id,
      history_enabled: history_client.enabled?,
      history_error: history_error,
      voice_calls_enabled: VoiceCalls::Configuration.enabled?
    }
  end

  private

  def history_filters(now)
    from_value = params[:from].presence
    to_value = params[:to].presence
    from = parse_time(from_value) || now.beginning_of_day
    to = parse_time(to_value) || now
    errors = []
    errors << "開始日時の形式が正しくありません" if from_value && !parse_time(from_value)
    errors << "終了日時の形式が正しくありません" if to_value && !parse_time(to_value)
    errors << "開始日時は終了日時より前にしてください" if from > to

    [
      { truck_id: params[:truck_id].to_s, from: from.strftime("%Y-%m-%dT%H:%M"),
        to: to.strftime("%Y-%m-%dT%H:%M") },
      from,
      to,
      errors.first
    ]
  end

  def parse_time(value)
    Time.zone.parse(value)
  rescue ArgumentError, TypeError
    nil
  end

  def find_selected_truck(value)
    return if value.blank?

    Truck.find_by(id: Integer(value, 10))
  rescue ArgumentError, TypeError
    nil
  end

  def load_history(truck, from, to, history_error)
    return [] if history_error || truck.nil?

    history_client.call(truck_id: truck.id, from: from, to: to)
  rescue TruckTracking::History::Error => error
    Rails.logger.error("トラックの軌跡を取得できませんでした: #{error.message}")
    @history_failed = true
    []
  end

  def history_client
    @history_client ||= TruckTracking::History.new
  end
end
