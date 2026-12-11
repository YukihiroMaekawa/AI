# frozen_string_literal: true

# 箱割り番号。箱割りの「実行」1回につき1レコードを作り、id 自体を箱割り番号として使う。
# 個別箱割りは1実行で1注文分、一括箱割り（バッチ）は1実行で複数注文分の箱が同じ run に属する。
# 伝票出力（US-13）が済むと exported_at がセットされる。
class PackingRun < ApplicationRecord
  include AuditLoggable
  has_many :shipment_boxes, inverse_of: :packing_run

  scope :recent, -> { order(id: :desc) }

  # 伝票未出力のものだけ
  scope :unexported, -> { where(exported_at: nil) }

  def boxes_count
    shipment_boxes.size
  end

  # 対象注文件数。まとめ出荷の箱は同梱注文をすべて数える
  # （箱の order_id は代表注文だけを指すため、明細経由で数える）
  def orders_count
    shipment_boxes.flat_map { |box| box.member_orders.map(&:id) }.uniq.size
  end

  def exported?
    exported_at.present?
  end
end
