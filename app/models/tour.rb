# frozen_string_literal: true

class Tour < ApplicationRecord
  include LabeledOptions
  include AuditLoggable

  has_many :sales_units, dependent: :restrict_with_error
  has_many :performances, dependent: :restrict_with_error

  validates :code, presence: true, uniqueness: true
  validates :name, presence: true
  validate :code_unchanged_while_sales_units_linked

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

  private

  def code_unchanged_while_sales_units_linked
    return unless will_save_change_to_code? && sales_units.exists?

    errors.add(:code, "販売単位が紐付いているツアーのコードは変更できません")
  end
end
