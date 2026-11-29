# frozen_string_literal: true

class Shelf < ApplicationRecord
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

  # 選択肢リスト用（在庫フォームの棚セレクト）
  def self.labeled_options
    ordered.map { |shelf| { id: shelf.id, label: shelf.full_label } }
  end
end
