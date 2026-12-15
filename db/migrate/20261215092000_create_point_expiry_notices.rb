# frozen_string_literal: true

# ポイント失効前通知の送信履歴。ロット×通知タイミング（30日前・7日前）で
# 1件だけ作り、一意インデックスで同じロットへの重複送信を防ぐ。
class CreatePointExpiryNotices < ActiveRecord::Migration[8.1]
  def change
    create_table :point_expiry_notices do |t|
      t.references :point_lot, null: false, foreign_key: true
      t.integer :notice_days, null: false
      t.string :status, null: false, default: "queued"
      t.string :email, null: false
      t.datetime :sent_at
      t.text :error_message

      t.timestamps
    end

    add_index :point_expiry_notices, %i[point_lot_id notice_days],
              unique: true, name: "index_point_expiry_notices_unique_lot_timing"
    add_check_constraint :point_expiry_notices, "notice_days > 0",
                         name: "point_expiry_notices_notice_days_positive"
    add_check_constraint :point_expiry_notices,
                         "status IN ('queued', 'sent', 'failed')",
                         name: "point_expiry_notices_status_valid"
  end
end
