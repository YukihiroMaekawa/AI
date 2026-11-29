# frozen_string_literal: true

class Location < ApplicationRecord
  belongs_to :warehouse
  has_many :shelves, dependent: :restrict_with_error

  validates :code, presence: true, uniqueness: { scope: :warehouse_id }
  validates :name, presence: true

  def label
    "#{code} #{name}"
  end

  scope :ordered, -> { order(:code) }

  # 棚の件数を shelves_count として持つ一覧用クエリ
  def self.with_shelves_count
    left_joins(:shelves)
      .select("locations.*, COUNT(shelves.id) AS shelves_count")
      .group("locations.id")
  end

  # 選択肢リスト用（棚・在庫のロケーションセレクト）
  def self.labeled_options
    ordered.map { |location| { id: location.id, label: location.label } }
  end
end
