# frozen_string_literal: true

class AdminMessageTemplate < ApplicationRecord
  include AuditLoggable

  FILTER_KEYS = [].freeze

  validates :content, presence: true, length: { maximum: 500 }

  scope :active_ordered, -> { where(active: true).order(:id) }
end
