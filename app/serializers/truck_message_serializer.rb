# frozen_string_literal: true

class TruckMessageSerializer
  def self.call(message)
    {
      id: message.id,
      sender_type: message.sender_type,
      sender_name: message.sender_name,
      message_kind: message.message_kind,
      content: message.content,
      created_at: message.created_at.iso8601
    }
  end
end
