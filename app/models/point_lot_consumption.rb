# frozen_string_literal: true

# ポイント利用時のロット消費内訳。注文登録で消費したロットと
# ポイント数を、利用台帳（PointTransaction kind: redeemed）に
# 紐付けて記録する。注文キャンセル時の返還では、この内訳に
# 沿って元のロットへ戻すため、返還のたびに有効期限が延びない。
class PointLotConsumption < ApplicationRecord
  include AuditLoggable

  belongs_to :point_transaction
  belongs_to :point_lot

  validates :points, numericality: { only_integer: true, greater_than: 0 }
  validates :point_lot_id, uniqueness: { scope: :point_transaction_id }
end
