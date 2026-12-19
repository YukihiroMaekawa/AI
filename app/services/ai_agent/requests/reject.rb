# frozen_string_literal: true

class AiAgent::Requests::Reject
  class Unauthorized < StandardError; end
  class AlreadyDecided < StandardError; end

  def self.call(request, user, reason: nil)
    raise Unauthorized unless user.can?("ai_agent_requests", "update")

    request.with_lock do
      raise AlreadyDecided unless request.pending?

      request.update!(
        status: "rejected", decided_by: user, decided_at: Time.current,
        decision_reason: reason.to_s.strip.presence
      )
    end
    request
  end
end
