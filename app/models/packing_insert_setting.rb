# frozen_string_literal: true

# 箱割り時に自動同梱する戸籍と数量の設定。
class PackingInsertSetting < ApplicationRecord
  include AuditLoggable

  TARGET_TYPES = {
    "all_orders" => "全注文",
    "product" => "商品",
    "product_plan" => "企画",
    "customer" => "顧客"
  }.freeze

  belongs_to :product, optional: true
  belongs_to :product_plan, optional: true
  belongs_to :customer, optional: true
  has_many :items, class_name: "PackingInsertSettingItem", dependent: :destroy,
                   inverse_of: :packing_insert_setting
  accepts_nested_attributes_for :items, allow_destroy: true

  validates :target_type, presence: true, inclusion: { in: TARGET_TYPES.keys }
  validate :target_reference_matches_type
  validate :target_record_exists
  validate :period_is_valid
  validate :has_active_items

  scope :ordered, -> { order(:starts_on, :ends_on, :id) }

  def target_label
    TARGET_TYPES.fetch(target_type)
  end

  def applies_to?(order, order_date:, product_ids:, product_plan_ids:)
    return false if starts_on && order_date < starts_on
    return false if ends_on && order_date > ends_on
    return true if target_type == "all_orders"
    return product_ids.include?(product_id) if target_type == "product"
    return product_plan_ids.include?(product_plan_id) if target_type == "product_plan"
    return order.customer_id == customer_id if target_type == "customer"

    false
  end

  private

  def target_reference_matches_type
    references = {
      "product" => product_id,
      "product_plan" => product_plan_id,
      "customer" => customer_id
    }
    return if references.all? { |type, value| type == target_type ? value.present? : value.blank? }

    errors.add(:base, "対象の種類に合わせて対象を1つだけ指定してください")
  end

  def target_record_exists
    association = {
      "product" => product,
      "product_plan" => product_plan,
      "customer" => customer
    }[target_type]
    return if target_type == "all_orders" || association.present?

    errors.add(:base, "対象が見つかりません")
  end

  def period_is_valid
    return if starts_on.nil? || ends_on.nil? || ends_on >= starts_on

    errors.add(:ends_on, "は開始日以降の日付を指定してください")
  end

  def has_active_items
    return if items.any? { |item| !item.marked_for_destruction? }

    errors.add(:items, "を1件以上指定してください")
  end
end
