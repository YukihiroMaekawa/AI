# frozen_string_literal: true

class Area < ApplicationRecord
  include LabeledOptions
  include AuditLoggable

  has_many :area_components, dependent: :destroy, inverse_of: :area
  has_many :warehouse_areas, dependent: :restrict_with_error
  has_many :warehouses, through: :warehouse_areas

  accepts_nested_attributes_for :area_components, allow_destroy: true

  validates :name, presence: true, uniqueness: true
  validate :has_area_component

  scope :ordered, -> { order(:name) }

  def label
    name
  end

  def component_labels
    area_components.map(&:label)
  end

  private

  def has_area_component
    return if area_components.any? { |component| !component.marked_for_destruction? }

    errors.add(:area_components, "を1件以上登録してください")
  end
end
