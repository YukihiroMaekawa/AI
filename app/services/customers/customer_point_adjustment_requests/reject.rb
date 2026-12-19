# frozen_string_literal: true

class Customers::CustomerPointAdjustmentRequests::Reject
  class Unauthorized < StandardError; end
  class AlreadyDecided < StandardError; end

  def self.call(request, user, reason:)
    PointAdjustmentRequest.transaction do
      request.lock!
      raise AlreadyDecided unless request.pending?
      raise Unauthorized unless request.approver_id == user.id

      request.update!(status: "rejected", decision_reason: reason, decided_at: Time.current)
    end
    request
  end
end
