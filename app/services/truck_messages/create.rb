# frozen_string_literal: true

module TruckMessages
  class Create
    def self.call(**attributes)
      new(**attributes).call
    end

    def initialize(vehicle_terminal:, sender_type:, sender_name:, content: nil, template: nil,
                   driver_session: nil)
      @vehicle_terminal = vehicle_terminal
      @sender_type = sender_type
      @sender_name = sender_name
      @content = template ? template.content : content
      @message_kind = template ? "template" : "free_text"
      @driver_session = driver_session
    end

    def call
      message = TruckMessage.new(
        vehicle_terminal: @vehicle_terminal,
        driver_session: @driver_session,
        sender_type: @sender_type,
        sender_name: @sender_name,
        message_kind: @message_kind,
        content: @content
      )
      return message unless free_text_allowed?(message)
      return message unless message.save

      TruckMessageBroadcaster.call(message)
      message
    end

    private

    def free_text_allowed?(message)
      return true unless @sender_type == "driver" && message.free_text?
      return true if @driver_session&.stopped?

      message.errors.add(:base, "走行中はフリーテキストを送信できません")
      false
    end
  end
end
