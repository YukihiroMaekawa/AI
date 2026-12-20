# frozen_string_literal: true

class SalesUnit < ApplicationRecord
  include LabeledOptions
  include AuditLoggable

  belongs_to :tour
  has_many :product_plans, dependent: :restrict_with_error

  validates :code, presence: true, uniqueness: { scope: :tour_id }
  validates :name, presence: true
  validate :code_and_tour_unchanged_while_product_plans_linked

  scope :ordered, -> { joins(:tour).order("tours.code", "sales_units.code") }

  FILTER_KEYS = %i[code name].freeze

  def self.search(code: nil, name: nil)
    scope = ordered
    scope = scope.where("sales_units.code ILIKE ?", "%#{code}%") if code.present?
    scope = scope.where("sales_units.name ILIKE ?", "%#{name}%") if name.present?
    scope
  end

  def label
    "#{product_plan_code} #{name}"
  end

  def product_plan_code
    "#{tour.code}-#{code}"
  end

  private

  def code_and_tour_unchanged_while_product_plans_linked
    return unless product_plans.exists?
    return unless will_save_change_to_code? || will_save_change_to_tour_id?

    errors.add(:base, "商品企画が紐付いている販売単位のコードとツアーは変更できません")
  end
end
