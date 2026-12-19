# frozen_string_literal: true

class Customers::CustomerPointAdjustmentRequests::Approve
  class Unauthorized < StandardError; end
  class AlreadyDecided < StandardError; end
  class SelfApproval < StandardError; end

  def self.call(request, user)
    PointAdjustmentRequest.transaction do
      request.lock!
      raise AlreadyDecided unless request.pending?
      raise SelfApproval if request.requester_id == user.id
      raise Unauthorized unless request.approver_id == user.id

      Customers::CustomerPoints::Adjust.call(
        request.customer,
        direction: request.direction,
        points: request.points,
        reason: request.reason
      )
      request.update!(status: "approved", decided_at: Time.current)
    end
    request
  end
end
