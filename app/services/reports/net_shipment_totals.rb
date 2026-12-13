# frozen_string_literal: true

# 期間内の出荷実績を商品ごとに集計する共通処理（在庫日数レポートと
# ABC分析で共用する単一の定義）。
#
# - 出庫日時（ShipmentBox#shipped_at）が期間内の箱明細
#   （ShipmentBoxItem）の数量を、引当元の在庫の商品で集計する
# - 返品登録のある箱の分は別に数える（呼び出し側で差し引く。
#   返品は需要ではないため。返品登録日ではなく、期間内に出庫された
#   箱が返品されたかどうかで見る）
#
# 戻り値は { product_id => [期間内出荷量, うち返品分] }。
class Reports::NetShipmentTotals
  def self.by_product(period_days:, now: Time.current)
    totals = {}
    shipped_items_in_period(period_days, now).each do |product_id, quantity, returned|
      shipped, returned_quantity = totals[product_id] || [ 0, 0 ]
      totals[product_id] = [
        shipped + quantity,
        returned_quantity + (returned ? quantity : 0)
      ]
    end
    totals
  end

  def self.shipped_items_in_period(period_days, now)
    ShipmentBoxItem
      .joins(shipment_box: [], allocation: :stock)
      .joins("LEFT JOIN shipment_returns " \
             "ON shipment_returns.shipment_box_id = shipment_boxes.id")
      .where(shipment_boxes: { shipped_at: (now - period_days.days)..now })
      .pluck("stocks.product_id", :quantity,
             Arel.sql("shipment_returns.id IS NOT NULL"))
  end
  private_class_method :shipped_items_in_period
end
