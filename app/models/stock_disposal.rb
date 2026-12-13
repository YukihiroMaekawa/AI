# frozen_string_literal: true

# 在庫の廃棄履歴。廃棄の実行（在庫数の減算と履歴の記録）は
# Inventory::StockDisposer がトランザクション内で行い、ここは記録そのものを表す。
class StockDisposal < ApplicationRecord
  include AuditLoggable
  belongs_to :stock
  belongs_to :disposal_reason

  validates :quantity, presence: true,
            numericality: { only_integer: true, greater_than: 0 }
end
