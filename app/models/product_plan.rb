# frozen_string_literal: true

# 商品企画（例: 2026春物、2026年夏ツアー）。販売期間を持ち、
# 期間外の企画に属する商品は注文登録できない。
class ProductPlan < ApplicationRecord
  include LabeledOptions
  include AuditLoggable

  SALES_TYPES = {
    "standard" => "通常販売",
    "ticket" => "チケット販売"
  }.freeze
  TICKET_ISSUANCE_METHODS = {
    "qr" => "QRコード",
    "paper" => "紙チケット",
    "convenience_store" => "コンビニ発券"
  }.freeze

  belongs_to :artist, optional: true
  belongs_to :sales_unit, optional: true
  has_many :products, dependent: :restrict_with_error
  has_many :packing_insert_settings, dependent: :restrict_with_error

  validates :code, presence: true, uniqueness: true
  validates :name, presence: true
  validates :sales_type, inclusion: { in: SALES_TYPES.keys }
  validates :ticket_issuance_method, inclusion: { in: TICKET_ISSUANCE_METHODS.keys },
                                     if: :ticket_sales?
  validates :artist, presence: true, if: :ticket_sales?
  validates :sales_unit, presence: true, if: :ticket_sales?
  validates :ticket_issuance_method, absence: true, unless: :ticket_sales?
  validates :sales_unit, absence: true, unless: :ticket_sales?
  before_validation :clear_issuance_method_unless_ticket
  before_validation :assign_code_from_sales_unit, if: :will_save_change_to_sales_unit_id?
  validate :sales_period_valid
  validate :sales_unit_period_inside_sales_period
  validate :sales_type_unchanged_while_products_linked
  validate :issuance_method_unchanged_while_products_linked
  validate :sales_unit_unchanged_while_products_linked

  scope :ordered, -> { order(:code) }

  FILTER_KEYS = %i[code name].freeze

  def self.sales_type_options
    SALES_TYPES.map { |value, label| { value: value, label: label } }
  end

  def self.ticket_issuance_method_options
    TICKET_ISSUANCE_METHODS.map { |value, label| { value: value, label: label } }
  end

  def ticket_sales?
    sales_type == "ticket"
  end

  def self.search(code: nil, name: nil)
    scope = ordered
    scope = scope.where("code ILIKE ?", "%#{code}%") if code.present?
    scope = scope.where("name ILIKE ?", "%#{name}%") if name.present?
    scope
  end

  # 指定日に販売できるか（期間の境界日を含む）
  def sellable_on?(date = Date.current)
    return false if sales_start_on && date < sales_start_on
    return false if sales_end_on && date > sales_end_on

    true
  end

  def label
    "#{code} #{name}"
  end

  # 画面表示用の販売期間ラベル（組み立てはサーバー側）
  def sales_period_label
    return "常時" if sales_start_on.nil? && sales_end_on.nil?

    "#{sales_start_on || '開始日なし'} 〜 #{sales_end_on || '終了日なし'}"
  end

  private

  def sales_period_valid
    return if sales_start_on.nil? || sales_end_on.nil?
    return if sales_end_on >= sales_start_on

    errors.add(:sales_end_on, "は販売開始日以降の日付を指定してください")
  end

  def sales_unit_period_inside_sales_period
    return if sales_unit&.application_starts_at.blank? || sales_unit&.application_ends_at.blank?
    return if (sales_start_on.nil? || sales_unit.application_starts_at.to_date >= sales_start_on) &&
              (sales_end_on.nil? || sales_unit.application_ends_at.to_date <= sales_end_on)

    errors.add(:sales_unit, "の申込期間は商品企画の販売期間内に設定してください")
  end

  def clear_issuance_method_unless_ticket
    self.ticket_issuance_method = nil unless ticket_sales?
  end

  def assign_code_from_sales_unit
    self.code = sales_unit.product_plan_code if sales_unit
  end

  def sales_type_unchanged_while_products_linked
    return unless will_save_change_to_sales_type? && products.exists?

    errors.add(:sales_type, "商品が紐付いている企画の販売区分は変更できません")
  end

  def issuance_method_unchanged_while_products_linked
    return unless will_save_change_to_ticket_issuance_method? && products.exists?

    errors.add(:ticket_issuance_method, "商品が紐付いている企画の発券方式は変更できません")
  end

  def sales_unit_unchanged_while_products_linked
    return unless will_save_change_to_sales_unit_id? && products.exists?

    errors.add(:sales_unit, "商品が紐付いている企画の販売単位は変更できません")
  end
end
