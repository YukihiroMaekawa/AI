# frozen_string_literal: true

class Shelf < ApplicationRecord
  include LabeledOptions
  include WebhookNotifiable

  # 棚の選択肢ラベルはロケーション名入りの full_label を使う
  self.options_label_method = :full_label
  belongs_to :location
  has_many :stocks, dependent: :restrict_with_error

  validates :code, presence: true, uniqueness: { scope: :location_id }

  # 削除ガード（文言はモデル側に持ち、コントローラは errors をそのまま返す）
  before_destroy :ensure_no_stocks, prepend: true

  def full_label
    "#{location.code} #{location.name} / 棚#{code}"
  end

  # 棚QRコードの接頭辞（SSoT）。照合側（InspectionVerifier）もこれを参照する
  QR_PREFIX = "SHELF1"

  # 棚QRコードの内容（倉庫コード・ロケーションコード・棚コード）。
  # 検品時に伝票QRと照合し、この棚のQRであることを確認するために使う。
  def qr_payload
    "#{QR_PREFIX}:#{location.warehouse.code}:#{location.code}:#{code}"
  end

  scope :ordered, -> { includes(:location).joins(:location).order("locations.code", :code) }

  def self.in_location(location_id)
    location_id.present? ? where(location_id: location_id) : all
  end

  private

  def ensure_no_stocks
    return unless stocks.exists?

    errors.add(:base, "在庫が存在する棚は削除できません")
    throw(:abort)
  end
end
