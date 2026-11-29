# frozen_string_literal: true

class Product < ApplicationRecord
  has_many :stocks, dependent: :restrict_with_error
  has_many :orders, dependent: :restrict_with_error

  PACKING_TYPES = {
    "small" => "小箱",
    "medium" => "中箱",
    "large" => "大箱",
    "fragile" => "壊れ物（専用梱包）"
  }.freeze

  validates :code, presence: true, uniqueness: true
  validates :name, presence: true
  validates :category, presence: true
  validates :weight_grams, presence: true,
            numericality: { only_integer: true, greater_than: 0 }
  validates :packing_type, presence: true, inclusion: { in: PACKING_TYPES.keys }

  def packing_label
    PACKING_TYPES[packing_type]
  end

  def self.packing_type_options
    PACKING_TYPES.map { |value, label| { value: value, label: label } }
  end
end
