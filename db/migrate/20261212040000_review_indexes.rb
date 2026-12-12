# frozen_string_literal: true

# インデックス見直し（最小限）。
# 追加: 一覧・業務処理で「ステータス絞り込み＋日付順」が頻出する注文・入庫予定・箱、
# 期限切れ再計算が毎日走査する在庫の賞味期限、増え続ける監査ログの機能＋日時。
# 削除: 複合インデックスの左端と重複する単独インデックス（複合側で同じ検索ができる）。
class ReviewIndexes < ActiveRecord::Migration[8.1]
  def change
    add_index :orders, %i[status delivery_date]
    add_index :inbound_schedules, %i[status scheduled_date]
    add_index :shipment_boxes, %i[status shipped_at]
    add_index :stocks, :expiry_date, where: "expiry_date IS NOT NULL"
    add_index :audit_logs, %i[feature created_at]

    remove_index :audit_logs, :feature
    remove_index :allocations, :order_line_id
    remove_index :inbound_schedule_lines, :inbound_schedule_id
    remove_index :locations, :warehouse_id
    remove_index :order_lines, :order_id
    remove_index :shelves, :location_id
    remove_index :shipment_boxes, :order_id
    remove_index :stocks, :product_id
    remove_index :webhook_delivery_attempts, :webhook_delivery_id
  end
end
