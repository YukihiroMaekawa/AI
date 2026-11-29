# frozen_string_literal: true

class Shelf < ApplicationRecord
  belongs_to :location

  validates :code, presence: true, uniqueness: { scope: :location_id }

  def label
    "#{location.code} / #{code}"
  end

  def full_label
    "#{location.code} #{location.name} / 棚#{code}"
  end
end
