# frozen_string_literal: true

class Artist < ApplicationRecord
  include LabeledOptions
  include AuditLoggable

  has_many :product_plans, dependent: :restrict_with_error

  validates :code, presence: true, uniqueness: true
  validates :name, presence: true

  scope :ordered, -> { order(:code) }

  FILTER_KEYS = %i[code name].freeze

  def self.search(code: nil, name: nil)
    scope = ordered
    scope = scope.where("code ILIKE ?", "%#{code}%") if code.present?
    scope = scope.where("name ILIKE ?", "%#{name}%") if name.present?
    scope
  end

  def label
    "#{code} #{name}"
  end
end
