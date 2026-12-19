# frozen_string_literal: true

class TruckMessagesController < ApplicationController
  def index
    terminals = VehicleTerminal.includes(:truck).ordered
    terminal = terminals.find_by(id: params[:vehicle_terminal_id]) || terminals.first
    messages = terminal ? terminal_messages(terminal) : []

    render inertia: "truck_messages/index", props: {
      vehicle_terminals: terminals.map { |record|
        { id: record.id, label: "#{record.terminal_code} / #{record.truck.vehicle_number}" }
      },
      vehicle_terminal_id: terminal&.id,
      messages: messages.map { |message| TruckMessageSerializer.call(message) },
      templates: AdminMessageTemplate.active_ordered.map { |template|
        { id: template.id, content: template.content }
      },
      stopped: terminal && active_session(terminal)&.stopped?
    }
  end

  def create
    terminal = VehicleTerminal.find(params[:vehicle_terminal_id])
    template = AdminMessageTemplate.active_ordered.find_by(id: params[:template_id]) if
      params[:template_id].present?
    if params[:template_id].present? && !template
      return redirect_to truck_messages_path(vehicle_terminal_id: terminal.id),
                         inertia: { errors: { base: "定型文が見つかりません" } }
    end

    message = TruckMessages::Create.call(
      vehicle_terminal: terminal,
      sender_type: "admin",
      sender_name: current_user.name,
      content: params[:content],
      template: template
    )
    return redirect_to truck_messages_path(vehicle_terminal_id: terminal.id),
                       inertia: { errors: { content: message.errors.full_messages } } unless message.persisted?

    redirect_to truck_messages_path(vehicle_terminal_id: terminal.id)
  end

  private

  def terminal_messages(terminal)
    terminal.truck_messages.order(created_at: :desc, id: :desc).limit(200).reverse
  end

  def active_session(terminal)
    terminal.driver_sessions.where(expires_at: Time.current..).order(expires_at: :desc).first
  end
end
