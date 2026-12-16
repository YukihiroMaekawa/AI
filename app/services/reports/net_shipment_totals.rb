# frozen_string_literal: true

# 期間内の出荷実績をSKUごとに集計する共通処理（在庫日数レポートと
# ABC分析で共用する単一の定義）。
#
# - 出庫日時（ShipmentBox#shipped_at）が期間内の箱明細
#   （ShipmentBoxItem）の数量を、引当元の在庫のSKUで集計する
# - 返品登録のある箱の分は別に数える（呼び出し側で差し引く。
#   返品は需要ではないため。返品登録日ではなく、期間内に出庫された
#   箱が返品されたかどうかで見る）
#
# 戻り値は { product_variant_id => [期間内出荷量, うち返品分] }。
class Reports::NetShipmentTotals
  def self.by_product_variant(period_days:, now: Time.current)
    # 箱明細を全件読み込まず、SKUごとの合計をSQLで集計する。
    # 返品は箱ごとに最大1件（一意インデックス）なので LEFT JOIN で
    # 数量が重複することはない
    ShipmentBoxItem
      .joins(shipment_box: [], allocation: :stock)
      .joins("LEFT JOIN shipment_returns " \
             "ON shipment_returns.shipment_box_id = shipment_boxes.id")
      .where(shipment_boxes: { shipped_at: (now - period_days.days)..now })
      .group("stocks.product_variant_id")
      .pluck(
        "stocks.product_variant_id",
        Arel.sql("SUM(shipment_box_items.quantity)"),
        Arel.sql("SUM(CASE WHEN shipment_returns.id IS NOT NULL " \
                 "THEN shipment_box_items.quantity ELSE 0 END)")
      )
      .to_h { |product_variant_id, shipped, returned| [ product_variant_id, [ shipped.to_i, returned.to_i ] ] }
  end
end
