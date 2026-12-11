# frozen_string_literal: true

# 返品の記録。対象は出荷済みの箱（伝票）単位で、数量は箱の全量のみ。
# 在庫数・引当済み数は一切変更しない。ステータスは連動する:
# 登録で箱が出庫済→返品済になり、取消で返品済→出庫済へ戻る。
# 注文ステータスは箱の状態から再計算する（一部返品／全返品／出荷済）。
# 同じ箱への登録は1回まで（DBの一意制約とバリデーションの両方で担保する）。
class ShipmentReturn < ApplicationRecord
  include AuditLoggable
  belongs_to :shipment_box
  belongs_to :return_reason

  validates :shipment_box, uniqueness: true
  validate :box_must_be_shipped

  # 箱・注文のステータス連動は、登録・取消と同じトランザクションで行う
  after_create :mark_box_returned
  after_destroy :mark_box_shipped

  scope :recent, -> { order(created_at: :desc, id: :desc) }

  private

  # 返品は出庫済みの箱だけが対象（出庫前の箱は返品ではないため。
  # 返品済みの箱への再登録は一意性バリデーションでも弾かれる）
  def box_must_be_shipped
    return if shipment_box.nil? || shipment_box.shipped?

    errors.add(:shipment_box, "は出荷済みの箱のみ返品登録できます")
  end

  def mark_box_returned
    shipment_box.update!(status: "returned")
    shipment_box.order.refresh_status_from_boxes!
  end

  # 取消時は箱を出庫済へ戻し、注文ステータスも再計算する。
  # 箱ごと削除される経路（注文・箱の削除に伴う dependent destroy）では、
  # 箱が既に無ければ何もしない
  def mark_box_shipped
    box = ShipmentBox.find_by(id: shipment_box_id)
    return if box.nil? || !box.returned?

    box.update!(status: "shipped")
    box.order.refresh_status_from_boxes!
  end
end
