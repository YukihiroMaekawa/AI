# frozen_string_literal: true

module DriverWorkSessions
  class Status
    def self.call(driver_session:)
      new(driver_session:).call
    end

    def initialize(driver_session:)
      @driver_session = driver_session
    end

    def call
      work_session = DriverWorkSession.includes(:driver_work_breaks, vehicle_inspection: :vehicle_inspection_results)
                                      .find_by(driver: driver_session.driver, ended_at: nil)
      {
        state: state_for(work_session),
        stopped: driver_session.stopped?,
        work_session: serialize_work_session(work_session),
        continuous_driving_seconds: driver_session.continuous_driving_seconds,
        continuous_driving_warning: driver_session.continuous_driving_warning?
      }
    end

    private

    attr_reader :driver_session

    def state_for(work_session)
      return "not_started" unless work_session
      return "on_break" if work_session.current_break

      "working"
    end

    def serialize_work_session(work_session)
      return unless work_session

      {
        id: work_session.id,
        started_at: work_session.started_at.iso8601,
        working_seconds: work_session.working_seconds,
        inspection: work_session.vehicle_inspection&.vehicle_inspection_results&.map do |result|
          { item_id: result.vehicle_inspection_item_id, name: result.item_name,
            passed: result.passed, note: result.note }
        end
      }
    end
  end
end
