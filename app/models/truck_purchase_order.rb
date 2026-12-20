# frozen_string_literal: true

class TruckPurchaseOrder < ApplicationRecord
  include AuditLoggable

  STATUSES = {
    "ordered" => "発注済み",
    "registered" => "トラック登録済み"
  }.freeze

  belongs_to :ai_agent_request
  belongs_to :warehouse

  validates :vehicle_type, :desired_delivery_on, :reason, presence: true
  validates :quantity, numericality: { only_integer: true, greater_than: 0 }
  validates :status, inclusion: { in: STATUSES.keys }

  scope :ordered, -> { where(status: "ordered") }

  def ordered?
    status == "ordered"
  end

  def label
    "トラック購入発注 ##{id}"
  end
end
