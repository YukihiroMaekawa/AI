# frozen_string_literal: true

# ロット・賞味期限管理: 在庫にロット番号・賞味期限・期限切れ数を追加する。
# 在庫の一意性は「商品 × 棚」から「商品 × 棚 × 賞味期限（ロット）」へ拡張する。
# 既存の在庫には期限なしロットとしてロット番号を付与する
# （形式は LotNumber サービスと一致させる: LOT-YYYYMMDD-<IDの下6桁>）。
class AddLotAndExpiryToStocks < ActiveRecord::Migration[8.1]
  def up
    add_column :stocks, :lot_number, :string
    add_column :stocks, :expiry_date, :date
    add_column :stocks, :expired_quantity, :integer, default: 0, null: false

    execute <<~SQL
      UPDATE stocks
      SET lot_number = 'LOT-' || to_char(created_at, 'YYYYMMDD') || '-' ||
                       lpad((id % 1000000)::text, 6, '0')
    SQL

    # ロット番号はレコード作成後（ID確定後）に Stock のコールバックで
    # 採番するため、DBの NOT NULL 制約は付けず一意性だけを担保する
    add_index :stocks, :lot_number, unique: true

    remove_index :stocks, column: %i[product_id shelf_id]
    # 期限なし（NULL）同士も一意にするため NULLS NOT DISTINCT を使う
    add_index :stocks, %i[product_id shelf_id expiry_date],
              unique: true, nulls_not_distinct: true,
              name: "index_stocks_on_product_id_and_shelf_id_and_expiry_date"
  end

  def down
    remove_index :stocks, name: "index_stocks_on_product_id_and_shelf_id_and_expiry_date"
    add_index :stocks, %i[product_id shelf_id], unique: true
    remove_index :stocks, :lot_number
    remove_column :stocks, :expired_quantity
    remove_column :stocks, :expiry_date
    remove_column :stocks, :lot_number
  end
end
