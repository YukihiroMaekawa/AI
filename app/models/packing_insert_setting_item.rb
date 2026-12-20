# frozen_string_literal: true

# 同梱設定内の戸籍と数量。
class PackingInsertSettingItem < ApplicationRecord
  include AuditLoggable

  belongs_to :packing_insert_setting, inverse_of: :items
  belongs_to :product_registry

  validates :quantity, presence: true,
                       numericality: { only_integer: true, greater_than: 0 }
  validate :product_registry_is_insert_item

  private

  def product_registry_is_insert_item
    return if product_registry&.insert_item?

    errors.add(:product_registry, "は同梱物フラグが設定された戸籍を指定してください")
  end
end
