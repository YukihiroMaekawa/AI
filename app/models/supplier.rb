# frozen_string_literal: true

# 仕入先マスター。入庫予定と発注が仕入先コード（CD）で参照し、
# 商品戸籍の既定仕入先からも参照される。
class Supplier < ApplicationRecord
  include LabeledOptions
  include WebhookNotifiable
  include AuditLoggable

  # 住所は監査ログへ複製しない（支払い先アドレスは
  # SupplierPaymentDestination 側で変更を監査ログに残す）
  audit_excluded_attributes %i[address]

  has_many :inbound_schedules, dependent: :restrict_with_error
  has_many :purchase_orders, dependent: :restrict_with_error
  has_many :payment_destinations, class_name: "SupplierPaymentDestination",
           dependent: :destroy, inverse_of: :supplier
  accepts_nested_attributes_for :payment_destinations, allow_destroy: true,
                                reject_if: :all_blank
  has_many :default_product_registries, class_name: "ProductRegistry",
           foreign_key: :default_supplier_id, dependent: :restrict_with_error,
           inverse_of: :default_supplier

  validates :code, presence: true, uniqueness: true
  validates :name, presence: true

  # 削除ガード（文言はモデル側に持ち、コントローラは errors をそのまま返す）
  before_destroy :ensure_not_referenced, prepend: true

  def label
    "#{code} #{name}"
  end

  scope :ordered, -> { order(:code) }

  # 一覧共通の絞り込みキー（ListFilters が参照する正）
  FILTER_KEYS = %i[code name].freeze

  # 仕入先マスター一覧の検索（部分一致、いずれも任意）
  def self.search(code: nil, name: nil)
    scope = ordered
    scope = scope.where("code ILIKE ?", "%#{code}%") if code.present?
    scope = scope.where("name ILIKE ?", "%#{name}%") if name.present?
    scope
  end

  private

  def ensure_not_referenced
    errors.add(:base, "入庫予定が存在する仕入先は削除できません") if inbound_schedules.exists?
    errors.add(:base, "発注が存在する仕入先は削除できません") if purchase_orders.exists?
    if default_product_registries.exists?
      errors.add(:base, "既定仕入先として設定されている仕入先は削除できません")
    end
    throw(:abort) if errors[:base].any?
  end
end
