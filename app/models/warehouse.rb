# frozen_string_literal: true

# 倉庫マスター。在庫管理の最上位キー（倉庫 > ロケーション > 棚）。
class Warehouse < ApplicationRecord
  include LabeledOptions
  include WebhookNotifiable
  include AuditLoggable
  has_many :locations, dependent: :restrict_with_error
  has_many :product_variant_stocks, dependent: :restrict_with_error
  has_many :inbound_schedules, dependent: :restrict_with_error
  has_many :stocktakings, dependent: :restrict_with_error
  has_many :trucks, dependent: :restrict_with_error
  has_many :warehouse_areas, dependent: :destroy
  has_many :areas, through: :warehouse_areas

  validates :code, presence: true, uniqueness: true
  validates :name, presence: true

  # 削除ガード（文言はモデル側に持ち、コントローラは errors をそのまま返す）
  before_destroy :ensure_not_referenced, prepend: true

  def label
    "#{code} #{name}"
  end

  scope :ordered, -> { order(:code) }

  # 既定の倉庫（倉庫を指定しない場面で使う、コード順の先頭）
  def self.default
    ordered.first
  end

  # ロケーションの件数を locations_count として持つ一覧用クエリ
  def self.with_locations_count
    left_joins(:locations)
      .select("warehouses.*, COUNT(locations.id) AS locations_count")
      .group("warehouses.id")
  end

  private

  def ensure_not_referenced
    errors.add(:base, "ロケーションが存在する倉庫は削除できません") if locations.exists?
    errors.add(:base, "入庫予定が存在する倉庫は削除できません") if inbound_schedules.exists?
    errors.add(:base, "棚卸しが存在する倉庫は削除できません") if stocktakings.exists?
    throw(:abort) if errors[:base].any?
  end
end
