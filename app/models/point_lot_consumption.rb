# frozen_string_literal: true

# ポイント利用時のロット消費内訳。消費したロットとポイント数を
# 利用台帳（PointTransaction kind: redeemed）に紐付けて記録し、
# 返還した内訳も返還台帳（kind: refunded）に記録する。返還では
# まだ返還されていない内訳に沿って元のロットへ戻すため、返還の
# たびに有効期限が延びず、一部返還後のキャンセルでも二重に戻らない。
class PointLotConsumption < ApplicationRecord
  include AuditLoggable

  belongs_to :point_transaction
  belongs_to :point_lot

  validates :points, numericality: { only_integer: true, greater_than: 0 }
  validates :point_lot_id, uniqueness: { scope: :point_transaction_id }
end
