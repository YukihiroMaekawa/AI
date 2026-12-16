# frozen_string_literal: true

# 入庫予定明細（入庫予定ヘッダーに対するSKU×予定数量の行）。
# 入庫確定時に、入庫先の棚（shelf_id）と確定日時（received_at）を記録する
# （入庫取消で棚在庫から差し引くために必要）。確定まではどちらも NULL。
class InboundScheduleLine < ApplicationRecord
  include AuditLoggable
  belongs_to :inbound_schedule
  belongs_to :product_variant
  belongs_to :shelf, optional: true

  validates :quantity, presence: true,
            numericality: { only_integer: true, greater_than: 0 }
  validates :product_variant_id, uniqueness: { scope: :inbound_schedule_id }
end
