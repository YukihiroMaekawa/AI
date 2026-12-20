# frozen_string_literal: true

# 商品戸籍（SKU単位の属性情報）。
# カテゴリ・重量・梱包・配送・梱包サイズ・容積率・在庫下限・既定仕入先・
# クーポン・同梱物フラグ・危険物・割れ物・定期配送可否は、
# 商品ではなくSKUごとに持つ。
# 監査は商品戸籍単位で記録する。
class ProductRegistry < ApplicationRecord
  include LabeledOptions
  include HasLabels
  include AuditLoggable

  has_label :packing_type, as: :packing

  PACKING_TYPES = {
    "small" => "小箱",
    "medium" => "中箱",
    "large" => "大箱",
    "fragile" => "壊れ物（専用梱包）"
  }.freeze
  PACKAGING_SIZES = [ 80, 100, 200 ].freeze
  PACKAGING_SIZE_OPTIONS = PACKAGING_SIZES.map do |size|
    { value: size.to_s, label: size.to_s }
  end.freeze

  # 取扱フラグの表示名（SSoT）。表示順は危険物を先にする
  HANDLING_LABELS = {
    hazardous: "危険物",
    fragile: "割れ物"
  }.freeze

  HANDLING_COLORS = {
    hazardous: "red",
    fragile: "orange"
  }.freeze

  belongs_to :product_variant, inverse_of: :product_registry
  belongs_to :default_supplier, class_name: "Supplier", optional: true
  has_many :packing_insert_setting_items, dependent: :restrict_with_error

  before_validation :clear_inventory_attributes, if: :artist_ticket?

  validates :category, presence: true, unless: :artist_ticket?
  validates :weight_grams, presence: true,
            numericality: { only_integer: true, greater_than: 0 }, unless: :artist_ticket?
  validates :packing_type, presence: true, inclusion: { in: PACKING_TYPES.keys },
                           unless: :artist_ticket?
  validates :packaging_size, inclusion: { in: PACKAGING_SIZES }, unless: :artist_ticket?
  validates :volume_rate, numericality: { only_integer: true,
                                            greater_than_or_equal_to: 1,
                                            less_than_or_equal_to: Shipping::BoxCapacity::CAPACITY },
            allow_nil: true
  validates :low_stock_threshold, numericality: { only_integer: true,
                                                  greater_than_or_equal_to: 0 },
            allow_nil: true

  validate :delivery_flags_exclusive
  validate :coupon_flag_kept_while_linked
  validate :insert_item_kept_while_linked
  validate :ticket_flag_cannot_change_with_operations

  # 1箱に入る個数（容積率から導出。未設定なら nil）
  def units_per_box
    Shipping::BoxCapacity.units_per_box(volume_rate)
  end

  def self.packaging_size_options
    PACKAGING_SIZE_OPTIONS
  end

  # 箱割りで伝票を分ける配送種別。メール便とクール便は排他
  def delivery_type
    return "mail" if mail_delivery
    return "cool" if cool_delivery

    "normal"
  end

  def handling_labels
    HANDLING_LABELS.filter_map { |flag, label| label if public_send(flag) }
  end

  def handling_badges
    HANDLING_LABELS.filter_map do |flag, label|
      { label: label, color: HANDLING_COLORS[flag] } if public_send(flag)
    end
  end

  private

  def clear_inventory_attributes
    self.category = nil
    self.weight_grams = nil
    self.packing_type = nil
    self.packaging_size = nil
    self.mail_delivery = false
    self.cool_delivery = false
    self.hazardous = false
    self.fragile = false
    self.volume_rate = nil
    self.low_stock_threshold = nil
    self.default_supplier = nil
    self.subscription_delivery = false
    self.insert_item = false
  end

  def ticket_flag_cannot_change_with_operations
    return unless will_save_change_to_artist_ticket?
    return unless product_variant&.persisted?
    return unless product_variant.stocks.exists? || product_variant.order_lines.exists? ||
                  product_variant.inbound_schedule_lines.exists? ||
                  product_variant.purchase_order_lines.exists? ||
                  product_variant.product_variant_stocks.exists?

    errors.add(:artist_ticket, "注文・在庫・入出庫・発注履歴のある特性では変更できません")
  end

  def delivery_flags_exclusive
    return unless mail_delivery && cool_delivery

    errors.add(:cool_delivery, "はメール便対応と同時には設定できません")
  end

  def coupon_flag_kept_while_linked
    return if coupon? || product_variant.nil? || !product_variant.persisted?
    return if product_variant.product_variant_coupons.empty?

    errors.add(:coupon, "はクーポンが紐付いている間は外せません")
  end

  def insert_item_kept_while_linked
    return if insert_item? || packing_insert_setting_items.empty?

    errors.add(:insert_item, "は同梱設定に紐付いている間は外せません")
  end
end
