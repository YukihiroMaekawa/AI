# frozen_string_literal: true

class Shelf < ApplicationRecord
  include LabeledOptions
  include WebhookNotifiable
  include AuditLoggable

  # 棚の選択肢ラベルはロケーション名入りの full_label を使う
  self.options_label_method = :full_label
  belongs_to :location
  has_many :stocks, dependent: :restrict_with_error
  has_many :inbound_schedule_lines, dependent: :restrict_with_error
  # 箱明細の引当元スナップショット（返品の在庫戻しの戻し先）
  has_many :shipment_box_items, foreign_key: :source_shelf_id,
           dependent: :restrict_with_error, inverse_of: :source_shelf

  validates :code, presence: true, uniqueness: { scope: :location_id }

  # 削除ガード（文言はモデル側に持ち、コントローラは errors をそのまま返す）
  before_destroy :ensure_not_referenced, prepend: true

  def full_label
    "#{location.label} / 棚#{code}"
  end

  # 棚QRコードの接頭辞（SSoT）。照合側（Shipping::InspectionVerifier）もこれを参照する
  QR_PREFIX = "SHELF1"

  # 棚QRコードの内容（倉庫コード・ロケーションコード・棚コード）。
  # 検品時に伝票QRと照合し、この棚のQRであることを確認するために使う。
  def qr_payload
    "#{QR_PREFIX}:#{location.warehouse.code}:#{location.code}:#{code}"
  end

  scope :ordered, -> { includes(:location).joins(:location).order("locations.code", :code) }

  # 指定した倉庫配下の棚（ロケーション経由で絞り込む）
  scope :in_warehouse, ->(warehouse_id) {
    joins(:location).where(locations: { warehouse_id: warehouse_id })
  }

  def self.in_location(location_id)
    location_id.present? ? where(location_id: location_id) : all
  end

  private

  def ensure_not_referenced
    errors.add(:base, "在庫が存在する棚は削除できません") if stocks.exists?
    errors.add(:base, "入庫実績が存在する棚は削除できません") if inbound_schedule_lines.exists?
    errors.add(:base, "出荷実績が存在する棚は削除できません") if shipment_box_items.exists?
    throw(:abort) if errors[:base].any?
  end
end
