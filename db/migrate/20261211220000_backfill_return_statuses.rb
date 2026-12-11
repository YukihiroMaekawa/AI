# frozen_string_literal: true

# 返品ステータスの追加に伴う既存データの移行。
# 従来は返品を記録してもステータスを変えなかったため、返品履歴のある箱を
# 「返品済」へ、対象注文のステータスを箱の状態から導出する新ルールへ合わせる。
# スキーマ変更はない（ステータスは文字列カラムの値の追加のみ）。
class BackfillReturnStatuses < ActiveRecord::Migration[8.1]
  def up
    # 返品履歴のある箱は返品済にする
    execute <<~SQL
      UPDATE shipment_boxes
      SET status = 'returned', updated_at = NOW()
      WHERE id IN (SELECT shipment_box_id FROM shipment_returns)
    SQL

    # 箱割り以降の注文は、箱の状態から注文ステータスを導出し直す
    # （Order#refresh_status_from_boxes! と同じルール）
    execute <<~SQL
      UPDATE orders
      SET status = derived.new_status, updated_at = NOW()
      FROM (
        SELECT order_id,
               CASE
                 WHEN bool_or(status = 'packed') THEN 'packed'
                 WHEN bool_and(status = 'returned') THEN 'fully_returned'
                 WHEN bool_or(status = 'returned') THEN 'partially_returned'
                 ELSE 'shipped'
               END AS new_status
        FROM shipment_boxes
        GROUP BY order_id
      ) AS derived
      WHERE orders.id = derived.order_id
        AND orders.status IN ('packed', 'shipped', 'partially_returned', 'fully_returned')
        AND orders.status <> derived.new_status
    SQL
  end

  def down
    # 返品済の箱を出庫済へ戻し、注文ステータスも旧ルール（全箱出庫で出荷済）へ戻す
    execute <<~SQL
      UPDATE shipment_boxes
      SET status = 'shipped', updated_at = NOW()
      WHERE status = 'returned'
    SQL

    execute <<~SQL
      UPDATE orders
      SET status = derived.new_status, updated_at = NOW()
      FROM (
        SELECT order_id,
               CASE
                 WHEN bool_or(status = 'packed') THEN 'packed'
                 ELSE 'shipped'
               END AS new_status
        FROM shipment_boxes
        GROUP BY order_id
      ) AS derived
      WHERE orders.id = derived.order_id
        AND orders.status IN ('packed', 'shipped', 'partially_returned', 'fully_returned')
        AND orders.status <> derived.new_status
    SQL
  end
end
