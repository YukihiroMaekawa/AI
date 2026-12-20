# frozen_string_literal: true

# 商品。商品コード・商品名と任意の商品企画・会場だけを持つ。
# 販売用商品CD・SKU・色・サイズ・販売金額は商品特性（ProductVariant）、
# カテゴリ・梱包サイズ・容積率・取扱属性などは商品戸籍（ProductRegistry）が持つ。
class Product < ApplicationRecord
  include LabeledOptions
  include WebhookNotifiable
  include AuditLoggable

  # 商品企画（任意。未設定なら常時販売可。期間外の企画の商品は注文登録不可）
  belongs_to :product_plan, optional: true
  belongs_to :venue, optional: true
  has_many :product_variants, -> { order(:sales_code) }, dependent: :destroy,
           inverse_of: :product
  has_many :packing_insert_settings, dependent: :restrict_with_error
  accepts_nested_attributes_for :product_variants, allow_destroy: true

  has_many :stocks, through: :product_variants
  has_many :order_lines, through: :product_variants
  has_many :inbound_schedule_lines, through: :product_variants
  has_many :purchase_order_lines, through: :product_variants
  has_many :product_variant_stocks, through: :product_variants
  has_many :product_variant_coupons, through: :product_variants
  has_many :coupons, through: :product_variant_coupons
  has_many :sales_records, through: :product_variants

  validates :code, presence: true, uniqueness: true
  validates :name, presence: true
  validate :at_least_one_variant
  validate :ticket_plan_configuration
  validate :ticket_variants_require_ticket_plan

  before_destroy :ensure_not_referenced, prepend: true

  scope :ordered, -> { order(:code) }
  scope :with_variants, lambda {
    includes(:product_plan, :venue,
             product_variants: [ { product_registry: :default_supplier },
                                 { image_attachment: :blob } ])
  }

  def label
    "#{code} #{name}"
  end

  # 注文登録できるか（企画未設定は常時可、企画ありは販売期間内のみ）
  def orderable_on?(date = Date.current)
    product_plan.nil? || product_plan.sellable_on?(date)
  end

  # 一覧共通の絞り込みキー（ListFilters が参照する正）
  FILTER_KEYS = %i[code name category fragile hazardous coupon].freeze

  # 商品マスター一覧の検索。コードは商品コード・販売用商品CD・SKUの
  # いずれかに部分一致すれば対象にする
  def self.search(code: nil, name: nil, category: nil, fragile: nil, hazardous: nil, coupon: nil)
    scope = ordered
    needs_variants = [ code, category, fragile, hazardous, coupon ].any?(&:present?)
    scope = scope.joins(product_variants: :product_registry).distinct if needs_variants
    if code.present?
      scope = scope.where(
        "products.code ILIKE :pattern OR product_variants.sales_code ILIKE :pattern " \
        "OR product_variants.sku ILIKE :pattern",
        pattern: "%#{code}%"
      )
    end
    scope = scope.where("products.name ILIKE ?", "%#{name}%") if name.present?
    if category.present?
      scope = scope.where("product_registries.category ILIKE ?", "%#{category}%")
    end
    scope = scope.where(product_registries: { fragile: true }) if flag_param?(fragile)
    scope = scope.where(product_registries: { hazardous: true }) if flag_param?(hazardous)
    scope = scope.where(product_registries: { coupon: true }) if flag_param?(coupon)
    scope
  end

  def self.flag_param?(value)
    value == true || value == "1" || value == "true"
  end
  private_class_method :flag_param?

  private

  def at_least_one_variant
    return if product_variants.any? { |variant| !variant.marked_for_destruction? }

    errors.add(:base, "商品特性を1件以上登録してください")
  end

  def ensure_not_referenced
    if stocks.exists? || order_lines.exists?
      errors.add(:base, "注文または在庫が存在する商品は削除できません")
    end
    errors.add(:base, "入庫予定が存在する商品は削除できません") if inbound_schedule_lines.exists?
    errors.add(:base, "発注が存在する商品は削除できません") if purchase_order_lines.exists?
    throw(:abort) if errors[:base].any?
  end

  def ticket_plan_configuration
    return unless product_plan&.ticket_sales?

    errors.add(:venue, "はチケット販売の商品に必須です") if venue.nil?
    return if product_variants.reject(&:marked_for_destruction?).all? do |variant|
      variant.product_registry&.artist_ticket? == digital_ticket?
    end

    errors.add(:base, ticket_registry_error)
  end

  def ticket_variants_require_ticket_plan
    return if product_plan&.ticket_sales?
    return unless product_variants.any? { |variant| variant.product_registry&.artist_ticket? }

    errors.add(:base, "アーティストチケットにはチケット販売の商品企画が必要です")
  end

  def digital_ticket?
    product_plan.ticket_issuance_method != "paper"
  end

  def ticket_registry_error
    return "紙チケットは通常の在庫管理対象として登録してください" unless digital_ticket?

    "QRコード・コンビニ発券のチケットはアーティストチケットフラグが必要です"
  end
end
