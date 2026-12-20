# frozen_string_literal: true

module Reports
  class DriverWorkReport
    def self.call(date: nil, period: nil, driver_id: nil)
      new(date:, period:, driver_id:).call
    end

    def initialize(date:, period:, driver_id:)
      @date = normalize_date(date)
      @period = period == "month" ? "month" : "day"
      @driver_id = normalize_driver_id(driver_id)
    end

    def call
      range = period_range
      sessions = DriverWorkSession.includes(:driver, { vehicle_terminal: :truck }, :driver_work_breaks,
                                             vehicle_inspection: :vehicle_inspection_results)
                                  .where(started_at: range)
                                  .order(started_at: :desc, id: :desc)
      sessions = sessions.where(driver_id: driver_id) if driver_id.present?
      rows = sessions.map { |session| serialize(session) }
      {
        date: date.iso8601,
        period: period,
        driver_id: driver_id&.to_s,
        total_working_seconds: rows.sum { |row| row[:working_seconds] },
        session_count: rows.length,
        failed_inspection_count: rows.sum do |row|
          (row[:inspection] || []).count { |result| !result[:passed] }
        end,
        rows: rows
      }
    end

    private

    attr_reader :date, :period, :driver_id

    def normalize_date(value)
      Date.iso8601(value.to_s)
    rescue ArgumentError
      Time.zone.today
    end

    def normalize_driver_id(value)
      return if value.blank?

      Integer(value).then { |id| id.positive? ? id : nil }
    rescue ArgumentError, TypeError
      nil
    end

    def period_range
      from = period == "month" ? date.beginning_of_month : date
      to = period == "month" ? date.end_of_month : date
      from.beginning_of_day..to.end_of_day
    end

    def serialize(session)
      inspection_results = session.vehicle_inspection&.vehicle_inspection_results || []
      {
        id: session.id,
        driver_id: session.driver_id,
        driver_code: session.driver.driver_code,
        driver_name: session.driver.name,
        vehicle_number: session.vehicle_terminal.truck.vehicle_number,
        started_at: session.started_at.iso8601,
        ended_at: session.ended_at&.iso8601,
        working_seconds: session.working_seconds,
        breaks: session.driver_work_breaks.map do |work_break|
          { started_at: work_break.started_at.iso8601, ended_at: work_break.ended_at&.iso8601 }
        end,
        inspection: inspection_results.map do |result|
          { name: result.item_name, passed: result.passed, note: result.note }
        end
      }
    end
  end
end
