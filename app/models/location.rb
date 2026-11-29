# frozen_string_literal: true

class Location < ApplicationRecord
  has_many :shelves, dependent: :restrict_with_error

  validates :code, presence: true, uniqueness: true
  validates :name, presence: true

  def label
    "#{code} #{name}"
  end
end
