# frozen_string_literal: true

class Shelf < ApplicationRecord
  include LabeledOptions

  # 棚の選択肢ラベルはロケーション名入りの full_label を使う
  self.options_label_method = :full_label
  belongs_to :location
  has_many :stocks, dependent: :restrict_with_error

  validates :code, presence: true, uniqueness: { scope: :location_id }

  def label
    "#{location.code} / #{code}"
  end

  def full_label
    "#{location.code} #{location.name} / 棚#{code}"
  end

  scope :ordered, -> { includes(:location).joins(:location).order("locations.code", :code) }

  def self.in_location(location_id)
    location_id.present? ? where(location_id: location_id) : all
  end
end
