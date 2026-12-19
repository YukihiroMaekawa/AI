# frozen_string_literal: true

module Api
  module V1
    class DriverMessagesController < ActionController::API
      include AuditLogging
      include DriverSessionAuthentication

      def index
        terminal = @driver_session.vehicle_terminal
        render json: {
          stopped: @driver_session.stopped?,
          templates: DriverMessageTemplate.active_ordered.map { |template|
            { id: template.id, content: template.content }
          },
          messages: terminal.truck_messages.order(created_at: :desc, id: :desc).limit(200)
                            .reverse.map { |message| TruckMessageSerializer.call(message) }
        }
      end

      def create
        template = DriverMessageTemplate.active_ordered.find_by(id: params[:template_id]) if
          params[:template_id].present?
        if params[:template_id].present? && !template
          return render json: { errors: [ "定型文が見つかりません" ] }, status: :not_found
        end

        message = TruckMessages::Create.call(
          vehicle_terminal: @driver_session.vehicle_terminal,
          driver_session: @driver_session,
          sender_type: "driver",
          sender_name: @driver_session.driver.name,
          content: params[:content],
          template: template
        )
        return render json: { errors: message.errors.full_messages },
                      status: :unprocessable_entity unless message.persisted?

        render json: { message: TruckMessageSerializer.call(message) }, status: :created
      end

      def update_status
        unless [ true, false, "true", "false" ].include?(params[:stopped])
          return render json: { errors: [ "停止状態を指定してください" ] },
                        status: :unprocessable_entity
        end

        stopped = ActiveModel::Type::Boolean.new.cast(params[:stopped])
        @driver_session.update!(stopped: stopped)
        TruckTerminalStatusBroadcaster.call(@driver_session.vehicle_terminal, stopped: stopped)
        render json: { stopped: @driver_session.stopped? }
      end

      private

      def audit_channel
        "api"
      end

      def audit_action_name
        action_name == "update_status" ? "set_stopped" : action_name
      end

      def audit_feature
        "vehicle_terminals"
      end
    end
  end
end
