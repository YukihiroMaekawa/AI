# frozen_string_literal: true

# 倉庫マスター。在庫管理の最上位キー（倉庫 > ロケーション > 棚）。
class Warehouse < ApplicationRecord
  has_many :locations, dependent: :restrict_with_error
  has_many :product_stocks, dependent: :restrict_with_error

  validates :code, presence: true, uniqueness: true
  validates :name, presence: true

  def label
    "#{code} #{name}"
  end

  scope :ordered, -> { order(:code) }

  def self.labeled_options
    ordered.map { |warehouse| { id: warehouse.id, label: warehouse.label } }
  end
end
