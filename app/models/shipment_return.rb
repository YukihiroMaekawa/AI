# frozen_string_literal: true

# 返品の記録。対象は出荷済みの箱（伝票）単位で、数量は箱の全量のみ。
# 在庫数・引当済み数・注文や箱のステータスは一切変更しない、記録のみの機能。
# 同じ箱への登録は1回まで（DBの一意制約とバリデーションの両方で担保する）。
class ShipmentReturn < ApplicationRecord
  include AuditLoggable
  belongs_to :shipment_box
  belongs_to :return_reason

  validates :shipment_box, uniqueness: true
  validate :box_must_be_shipped

  scope :recent, -> { order(created_at: :desc, id: :desc) }

  private

  # 返品は出荷済みの箱だけが対象（出庫前の箱は返品ではないため）
  def box_must_be_shipped
    return if shipment_box.nil? || shipment_box.shipped?

    errors.add(:shipment_box, "は出荷済みの箱のみ返品登録できます")
  end
end
