# frozen_string_literal: true

class Customers::CustomerPointAdjustmentRequests::Create
  def self.call(customer:, requester:, approver_id:, direction:, points:, reason:)
    approver = User.active.confirmed.find(approver_id)
    request = PointAdjustmentRequest.new(
      customer: customer,
      requester: requester,
      approver: approver,
      direction: direction,
      points: points,
      reason: reason,
      status: "pending"
    )
    amount = Integer(points, exception: false) if points.to_s.match?(/\A\d+\z/)
    unless amount&.positive? && amount <= 2_147_483_647
      request.errors.add(:points, "は1以上の整数で入力してください")
      raise ActiveRecord::RecordInvalid, request
    end
    request.points = amount

    request.save!
    request
  end
end
