# frozen_string_literal: true

# 商品特性（販売用商品CD・SKU・色・サイズ・チケット種別・販売金額・税率）。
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
  has_many :application_choices, dependent: :restrict_with_error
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
  validate :ticket_type_presence
  validate :ticket_type_unique_within_product
  validate :image_format_and_size

  before_validation :touch_for_image_removal
  before_validation :clear_ticket_type_unless_ticket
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
    inventory_managed.with_product_and_registry.ordered_by_sku.map do |variant|
      { id: variant.id, label: variant.sku_label }
    end
  end

  scope :inventory_managed, -> {
    joins(:product_registry).where(product_registries: { artist_ticket: false })
  }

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
    return ticket_type if ticket_product?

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

  def inventory_managed?
    !product_registry&.artist_ticket?
  end

  def ticket_product?
    product&.product_plan&.ticket_sales? || false
  end

  def ticket_issuance_method
    product&.product_plan&.ticket_issuance_method
  end

  def artist_ticket?
    product_registry&.artist_ticket? || false
  end

  # 商品戸籍の属性は product_registry 経由で読む（戸籍は必須。
  # 読み取り時に未保存の戸籍を build する互換層は置かない）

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

  private

  def clear_ticket_type_unless_ticket
    self.ticket_type = nil unless ticket_product?
  end

  def color_size_unique_within_product
    return if ticket_product?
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

  def ticket_type_presence
    return unless ticket_product?
    return if ticket_type.present?

    errors.add(:ticket_type, "を入力してください")
  end

  def ticket_type_unique_within_product
    return unless ticket_product?
    return if ticket_type.blank? || (product_id.nil? && product.nil?)

    siblings = product ? product.product_variants : self.class.where(product_id: product_id)
    duplicate = siblings.any? do |sibling|
      !sibling.equal?(self) && !(persisted? && sibling.id == id) &&
        !sibling.marked_for_destruction? && sibling.ticket_type == ticket_type
    end
    errors.add(:ticket_type, "は同じ商品内で重複できません") if duplicate
  end
end
