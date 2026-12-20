# frozen_string_literal: true

# 顧客ランク（5段階）とポイント還元率の判定（SSoT）。
# ランクは累計購入金額で自動判定し、閾値と還元率はここでのみ定義する。
#
# 累計購入金額の定義:
# - 出荷完了した注文（出荷済・一部返品・全返品）の税込合計
#   （クーポン割引後・ポイント割引後。注文の total_amount と同じ定義）の総和
# - 返品分は引く（純額）。注文ごとに、税込合計へ「返品されていない
#   明細金額（税抜）の割合」を掛けた額を数える。返品割合の定義は
#   付与取消（ReconcileReturnRevocation）と揃える。全返品の注文は0円
# - 価格未設定の明細を含む注文は金額未確定のため含めない
# - キャンセル・未出荷・引当済・箱割り済・一部出荷済みの注文は含めない
#
# 付与時点の判定では、出荷完了した当該注文も累計に含める
# （ステータス遷移後に付与するため、表示ランクと付与率が一致する）。
class Customers::CustomerRank
  # ランク表（累計購入金額の下限と還元率）。下限の小さい順に並べる
  TIERS = [
    { rank: 1, min_cumulative_amount: 0, point_rate_percent: 1 },
    { rank: 2, min_cumulative_amount: 100_000, point_rate_percent: 2 },
    { rank: 3, min_cumulative_amount: 300_000, point_rate_percent: 3 },
    { rank: 4, min_cumulative_amount: 500_000, point_rate_percent: 4 },
    { rank: 5, min_cumulative_amount: 1_000_000, point_rate_percent: 5 }
  ].freeze

  # 累計購入金額に数える注文ステータス（出荷完了したもの）
  PURCHASED_STATUSES = %w[shipped ticket_issued partially_returned fully_returned].freeze

  # 累計購入金額の集計SQL（注文単位の税込合計へ返品されていない
  # 明細金額の割合を掛けた純額を、顧客ごとに合計する）
  CUMULATIVE_AMOUNTS_SQL = <<~SQL.squish
    SELECT customer_id,
           SUM(CASE WHEN line_amount_total > 0
                 THEN GREATEST(total_before_points - used_points, 0)
                      * GREATEST(line_amount_total - returned_line_amount, 0)
                      / line_amount_total
                 ELSE GREATEST(total_before_points - used_points, 0)
                 END) AS cumulative_amount
    FROM (
      SELECT orders.customer_id AS customer_id,
             orders.used_points AS used_points,
             SUM(order_lines.quantity * order_lines.unit_price) AS line_amount_total,
             COALESCE((
               SELECT SUM(items.quantity * returned_lines.unit_price)
               FROM shipment_box_items AS items
               INNER JOIN shipment_boxes
                 ON shipment_boxes.id = items.shipment_box_id
               INNER JOIN allocations
                 ON allocations.id = items.allocation_id
               INNER JOIN order_lines AS returned_lines
                 ON returned_lines.id = allocations.order_line_id
               WHERE returned_lines.order_id = orders.id
                 AND shipment_boxes.status = 'returned'
             ), 0) AS returned_line_amount,
             GREATEST(SUM(order_lines.quantity * order_lines.unit_price)
               - COALESCE(SUM(order_lines.coupon_discount_amount), 0) + COALESCE((
               SELECT SUM(taxable * tax_rate / 100)
               FROM (
                 SELECT SUM(lines.quantity * lines.unit_price) AS taxable,
                        lines.tax_rate AS tax_rate
                 FROM order_lines AS lines
                 WHERE lines.order_id = orders.id
                 GROUP BY lines.tax_rate
               ) AS tax_groups
             ), 0), 0) AS total_before_points
      FROM orders
      INNER JOIN order_lines ON order_lines.order_id = orders.id
      WHERE orders.customer_id IN (:customer_ids)
        AND orders.status IN (:statuses)
        AND NOT EXISTS (
          SELECT 1 FROM order_lines AS unpriced
          WHERE unpriced.order_id = orders.id AND unpriced.unit_price IS NULL
        )
      GROUP BY orders.id, orders.customer_id, orders.used_points
    ) AS order_totals
    GROUP BY customer_id
  SQL

  class << self
    # ランク番号の一覧（セグメント条件の選択肢などに使う）
    def ranks
      TIERS.map { |tier| tier[:rank] }
    end

    # 累計購入金額に対するランク表の行
    def tier_for(cumulative_amount)
      TIERS.reverse.find { |tier| cumulative_amount >= tier[:min_cumulative_amount] } || TIERS.first
    end

    # 顧客1件のランク情報（画面・API・AI照会の表示用）
    def info_for(customer)
      info_for_amount(cumulative_amount(customer))
    end

    # 複数顧客のランク情報をまとめて求める（一覧表示のN+1回避）。
    # 戻り値は customer.id => ランク情報
    def infos_for(customers)
      amounts = cumulative_amounts(customers.map(&:id))
      customers.to_h { |customer| [ customer.id, info_for_amount(amounts.fetch(customer.id, 0)) ] }
    end

    # 顧客1件の累計購入金額（円）
    def cumulative_amount(customer)
      cumulative_amounts([ customer.id ]).fetch(customer.id, 0)
    end

    # 複数顧客の累計購入金額を1クエリで集計する。
    # 税額は注文ごと・税率ごとに切り捨てる TaxCalculator のルールに合わせ、
    # 注文単位の税込合計をSQLで求めてから顧客ごとに合計する。
    # 金額は0以上のみのため、整数除算の切り捨てがそのまま端数処理になる。
    def cumulative_amounts(customer_ids)
      ids = Array(customer_ids).compact.uniq
      return {} if ids.empty?

      rows = Order.connection.select_all(
        Order.sanitize_sql_array([ CUMULATIVE_AMOUNTS_SQL,
                                   { customer_ids: ids, statuses: PURCHASED_STATUSES } ])
      )
      rows.to_h { |row| [ row["customer_id"], row["cumulative_amount"].to_i ] }
    end

    private

    def info_for_amount(cumulative_amount)
      tier = tier_for(cumulative_amount)
      {
        rank: tier[:rank],
        rank_label: "ランク#{tier[:rank]}",
        point_rate_percent: tier[:point_rate_percent],
        cumulative_purchase_amount: cumulative_amount
      }
    end
  end
end
