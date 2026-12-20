# frozen_string_literal: true

module Api
  module V1
    class DriverWorkSessionsController < ActionController::API
      include AuditLogging
      include DriverSessionAuthentication

      def show
        render json: DriverWorkSessions::Status.call(driver_session: @driver_session)
      end

      def start
        transition(:start)
      end

      def start_break
        transition(:start_break)
      end

      def end_break
        transition(:end_break)
      end

      def finish
        transition(:end)
      end

      def inspection_items
        render json: {
          items: VehicleInspectionItem.active_ordered.map { |item|
            { id: item.id, name: item.name }
          }
        }
      end

      def submit_inspection
        inspection = DriverWorkSessions::InspectionSubmission.call(
          driver_session: @driver_session,
          results: params[:results]
        )
        render json: {
          checked_at: inspection.checked_at.iso8601,
          results: inspection.vehicle_inspection_results.map do |result|
            { item_id: result.vehicle_inspection_item_id, name: result.item_name,
              passed: result.passed, note: result.note }
          end
        }, status: :created
      rescue DriverWorkSessions::InspectionSubmission::InvalidSubmission => e
        render json: { errors: [ e.message ] }, status: :unprocessable_entity
      end

      private

      def transition(action)
        DriverWorkSessions::Transition.call(driver_session: @driver_session, action:)
        render json: DriverWorkSessions::Status.call(driver_session: @driver_session)
      rescue DriverWorkSessions::Transition::InvalidTransition => e
        render json: { errors: [ e.message ] }, status: :unprocessable_entity
      end

      def audit_channel
        "api"
      end

      def audit_feature
        "driver_work_reports"
      end

      def audit_action_name
        {
          "start" => "start_work",
          "start_break" => "start_break",
          "end_break" => "end_break",
          "finish" => "end_work",
          "inspection_items" => "index",
          "submit_inspection" => "submit_inspection"
        }.fetch(action_name, action_name)
      end
    end
  end
end
