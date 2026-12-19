# frozen_string_literal: true

class PointAdjustmentRequest < ApplicationRecord
  include AuditLoggable
  include HasLabels

  STATUSES = {
    "pending" => "申請中",
    "approved" => "承認済み",
    "rejected" => "却下"
  }.freeze

  DIRECTIONS = {
    "increase" => "増やす",
    "decrease" => "減らす"
  }.freeze

  has_label :status

  enum :status, STATUSES.keys.index_with(&:itself), validate: true

  belongs_to :customer
  belongs_to :requester, class_name: "User"
  belongs_to :approver, class_name: "User"

  validates :direction, inclusion: { in: DIRECTIONS.keys }
  validates :points, numericality: { only_integer: true, greater_than: 0 }
  validates :reason, length: { maximum: 255 }
  validates :decision_reason, length: { maximum: 255 }
  validate :requester_and_approver_must_differ

  scope :recent, -> { order(created_at: :desc, id: :desc) }

  def direction_label
    DIRECTIONS.fetch(direction)
  end

  private

  def requester_and_approver_must_differ
    return unless requester_id.present? && requester_id == approver_id

    errors.add(:approver, "は申請者と別のユーザーを指定してください")
  end
end
