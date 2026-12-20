# frozen_string_literal: true

module DriverWorkSessions
  class Transition
    class InvalidTransition < StandardError; end

    def self.call(driver_session:, action:)
      new(driver_session:, action:).call
    end

    def initialize(driver_session:, action:)
      @driver_session = driver_session
      @action = action.to_sym
    end

    def call
      return start_work if action == :start

      work_session = active_work_session
      raise InvalidTransition, "勤務中の記録がありません" unless work_session

      work_session.with_lock do
        {
          start_break: -> { start_break(work_session) },
          end_break: -> { end_break(work_session) },
          end: -> { end_work(work_session) }
        }.fetch(action) { raise InvalidTransition, "操作を実行できません" }.call
      end
      work_session
    end

    private

    attr_reader :driver_session, :action

    def start_work
      work_session = nil
      Driver.transaction do
        driver_session.driver.with_lock do
          if DriverWorkSession.exists?(driver: driver_session.driver, ended_at: nil)
            raise InvalidTransition, "勤務中の記録があります"
          end

          work_session = DriverWorkSession.create!(
            driver: driver_session.driver,
            vehicle_terminal: driver_session.vehicle_terminal,
            started_at: Time.current
          )
          driver_session.update!(stopped: true, driving_started_at: nil)
        end
      end
      work_session
    rescue ActiveRecord::RecordNotUnique
      raise InvalidTransition, "勤務中の記録があります"
    end

    def start_break(work_session)
      raise InvalidTransition, "休憩中です" if work_session.current_break

      work_session.driver_work_breaks.create!(started_at: Time.current)
      stop_driving
    end

    def end_break(work_session)
      work_break = work_session.current_break
      raise InvalidTransition, "休憩中ではありません" unless work_break

      work_break.update!(ended_at: Time.current)
    end

    def end_work(work_session)
      raise InvalidTransition, "休憩を終了してから勤務を終了してください" if work_session.current_break

      work_session.update!(ended_at: Time.current)
      stop_driving
    end

    def stop_driving
      driver_session.update!(stopped: true, driving_started_at: nil)
    end

    def active_work_session
      DriverWorkSession.find_by(driver: driver_session.driver, ended_at: nil)
    end
  end
end
