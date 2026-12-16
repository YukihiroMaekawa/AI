# frozen_string_literal: true

# 商品特性（販売用商品CD・SKU・色・サイズ・販売金額・税率）。
# 色×サイズごとに1行を持ち、注文は販売用商品CD単位、
# 在庫・入庫・発注はSKU単位でこの行を参照する。
# SKU単位の属性は商品戸籍（ProductRegistry）が持つ。
# 監査は商品特性単位で記録する。
class ProductVariant < ApplicationRecord
  include LabeledOptions
  include AuditLoggable

  belongs_to :product, inverse_of: :product_variants
  has_one :product_registry, dependent: :destroy, inverse_of: :product_variant
  accepts_nested_attributes_for :product_registry, update_only: true

  has_many :stocks, dependent: :restrict_with_error
  has_many :order_lines, dependent: :restrict_with_error
  has_many :inbound_schedule_lines, dependent: :restrict_with_error
  has_many :purchase_order_lines, dependent: :restrict_with_error
  has_many :product_variant_stocks, dependent: :destroy
  has_many :product_variant_coupons, dependent: :destroy, inverse_of: :product_variant
  has_many :coupons, through: :product_variant_coupons
  has_many :sales_records, dependent: :nullify

  # 商品画像は色・サイズごとに1枚。保存先は開発・テストがローカル、本番が GCS
  has_one_attached :image
  IMAGE_CONTENT_TYPES = %w[image/png image/jpeg image/gif image/webp].freeze
  IMAGE_MAX_BYTE_SIZE = 5.megabytes
  attribute :remove_image, :boolean, default: false
  attribute :image_filename, :string

  validates :sales_code, presence: true, uniqueness: true
  validates :sku, presence: true, uniqueness: true
  validates :price, numericality: { only_integer: true, greater_than_or_equal_to: 0 },
            allow_nil: true
  validates :tax_rate, presence: true, inclusion: { in: ->(_) { TaxCalculator::RATES } }
  validates :product_registry, presence: true
  validate :color_size_unique_within_product
  validate :image_format_and_size

  before_validation :touch_for_image_removal
  before_save :remember_image_replacement
  after_commit :purge_image_if_requested, on: :update
  before_destroy :ensure_not_referenced, prepend: true

  scope :ordered, -> { order(:sales_code) }
  scope :ordered_by_sku, -> { order(:sku) }
  scope :with_product_and_registry, lambda {
    includes(:product, product_registry: :default_supplier).with_attached_image
  }

  def self.tax_rate_options
    TaxCalculator.rate_options
  end

  # 注文画面用（販売用商品CD順・販売用商品CDラベル）
  def self.sales_options
    with_product_and_registry.ordered.map { |variant| { id: variant.id, label: variant.label } }
  end

  # 在庫・入庫・発注画面用（SKU順・SKUラベル）
  def self.sku_options
    with_product_and_registry.ordered_by_sku.map do |variant|
      { id: variant.id, label: variant.sku_label }
    end
  end

  # クーポン紐付け候補（戸籍のクーポンフラグが立った販売用商品CD）
  def self.coupon_options
    joins(:product_registry).where(product_registries: { coupon: true }).sales_options
  end

  def product_code
    product&.code
  end

  def product_name
    product&.name
  end

  def variant_label
    [ color, size ].compact_blank.join(" ")
  end

  # 注文・販売側の表示名（販売用商品CD＋商品名＋色・サイズ）
  def label
    [ sales_code, product_name, variant_label ].compact_blank.join(" ")
  end

  # 在庫・入庫・発注側の表示名（SKU＋商品名＋色・サイズ）
  def sku_label
    [ sku, product_name, variant_label ].compact_blank.join(" ")
  end

  def orderable_on?(date = Date.current)
    product.nil? || product.orderable_on?(date)
  end

  # 商品戸籍の属性は特性からそのまま読めるようにする
  delegate :category, :weight_grams, :packing_type, :packing_label,
           :mail_delivery, :cool_delivery, :volume_rate, :low_stock_threshold,
           :default_supplier, :default_supplier_id, :coupon, :coupon?,
           :hazardous, :hazardous?, :fragile, :fragile?,
           :delivery_type, :handling_labels, :handling_badges, :units_per_box,
           to: :registry

  def registry
    product_registry || build_product_registry
  end

  def image_path
    return nil unless image.attached?

    Rails.application.routes.url_helpers.rails_blob_path(image, only_path: true)
  end

  def image=(attachable)
    previous_filename = image.attached? ? image.filename.to_s : nil
    super
    record_image_filename_change(previous_filename)
  end

  def remove_image=(value)
    previous_filename = image.attached? ? image.filename.to_s : nil
    super
    record_image_filename_change(previous_filename, removed: remove_image) if remove_image
  end

  # 全倉庫合計の未引当数（期限切れ分を含み、ロット単位の0丸めもしない）。
  # 真実はSKU×倉庫の集計（product_variant_stocks）側にある
  def total_unallocated_quantity
    product_variant_stocks.sum("quantity - allocated_quantity")
  end

  def low_stock?
    low_stock_threshold.present? && total_unallocated_quantity < low_stock_threshold
  end

  # 在庫アラート対象のSKU一覧をSKU順で返す
  def self.low_stock_alerts(limit: nil)
    scope = low_stock_alert_scope
              .select("product_variants.*",
                      "COALESCE(SUM(product_variant_stocks.quantity - " \
                      "product_variant_stocks.allocated_quantity), 0) " \
                      "AS unallocated_quantity_value")
              .ordered_by_sku
    scope = scope.limit(limit) if limit
    scope.map do |variant|
      { product_variant: variant,
        unallocated_quantity: variant.unallocated_quantity_value.to_i }
    end
  end

  def self.low_stock_alerts_count
    from(low_stock_alert_scope.select("product_variants.id"), :product_variants).count
  end

  def self.low_stock_alert_scope
    joins(:product_registry)
      .where.not(product_registries: { low_stock_threshold: nil })
      .left_joins(:product_variant_stocks)
      .group("product_variants.id", "product_registries.low_stock_threshold")
      .having("COALESCE(SUM(product_variant_stocks.quantity - " \
              "product_variant_stocks.allocated_quantity), 0) " \
              "< product_registries.low_stock_threshold")
  end
  private_class_method :low_stock_alert_scope

  private

  def color_size_unique_within_product
    return if product_id.nil? && product.nil?
    return if color.blank? && size.blank?

    siblings = product ? product.product_variants : self.class.where(product_id: product_id)
    duplicate = siblings.any? do |sibling|
      !sibling.equal?(self) && !(persisted? && sibling.id == id) &&
        !sibling.marked_for_destruction? &&
        sibling.color.presence == color.presence && sibling.size.presence == size.presence
    end
    errors.add(:base, "同じ商品に同じ色・サイズの商品特性は登録できません") if duplicate
  end

  def image_format_and_size
    return unless image.attached?

    unless IMAGE_CONTENT_TYPES.include?(image.blob.content_type)
      errors.add(:image, "は PNG / JPEG / GIF / WebP 形式の画像を指定してください")
    end
    return unless image.blob.byte_size > IMAGE_MAX_BYTE_SIZE

    errors.add(:image, "は #{IMAGE_MAX_BYTE_SIZE / 1.megabyte}MB 以下の画像を指定してください")
  end

  def touch_for_image_removal
    self.updated_at = Time.zone.now if remove_image && persisted?
  end

  def remember_image_replacement
    @image_replaced = attachment_changes.key?("image")
  end

  def purge_image_if_requested
    return unless remove_image && image.attached?
    return if @image_replaced

    self.remove_image = false
    image.purge
  end

  def record_image_filename_change(previous_filename, removed: false)
    current_filename = removed ? nil : (image.attached? ? image.filename.to_s : nil)
    self.image_filename = previous_filename
    clear_attribute_changes([ :image_filename ])
    self.image_filename = current_filename
  end

  def ensure_not_referenced
    if stocks.exists? || order_lines.exists?
      errors.add(:base, "注文または在庫が存在する商品特性は削除できません")
    end
    if inbound_schedule_lines.exists?
      errors.add(:base, "入庫予定が存在する商品特性は削除できません")
    end
    if purchase_order_lines.exists?
      errors.add(:base, "発注が存在する商品特性は削除できません")
    end
    throw(:abort) if errors[:base].any?
  end
end
