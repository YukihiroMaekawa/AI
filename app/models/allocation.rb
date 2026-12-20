# frozen_string_literal: true

class Allocation < ApplicationRecord
  include AuditLoggable
  belongs_to :order_line
  belongs_to :stock
  has_one :order, through: :order_line
  has_many :shipment_box_items, dependent: :destroy

  validates :quantity, presence: true,
            numericality: { only_integer: true, greater_than: 0 }
  validates :stock_id, uniqueness: { scope: :order_line_id }
  validate :inventory_managed_variant

  # 引当明細の表示順（ロケーションコード・棚コードの若い順）。
  # 在庫・SKUも一緒に読み込む。
  scope :ordered, -> {
    includes(stock: [ { product_variant: [ :product, :product_registry ] }, { shelf: :location } ])
      .joins(stock: { shelf: :location })
      .order("locations.code", "shelves.code")
  }


  # 検品済みか
  def inspected?
    inspected_at.present?
  end

  # 検品用QRコードの接頭辞（SSoT）。照合側（Shipping::InspectionVerifier）もこれを参照する
  QR_PREFIX = "CHK1"

  # 検品用QRコードの内容（注文番号・SKU・ロケーション・棚・引当ID）
  def qr_payload
    "#{QR_PREFIX}:#{order.order_number}:#{stock.product_variant.sku}:#{stock.shelf.location.code}:#{stock.shelf.code}:#{id}"
  end

  private

  def inventory_managed_variant
    return if stock.nil? || stock.product_variant.inventory_managed?

    errors.add(:stock, "チケット商品は在庫引当できません")
  end
end
