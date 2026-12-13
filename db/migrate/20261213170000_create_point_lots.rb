# frozen_string_literal: true

# ポイント有効期限: 付与単位（ロット）ごとに有効期限を持たせる。
# 既存残高は移行日から6か月有効なロットとして引き継ぐ
# （期限なしだった残高を即失効させないための猶予）。
# 失効・手動調整など注文に紐付かない台帳行のため、注文番号は任意にする。
class CreatePointLots < ActiveRecord::Migration[8.1]
  def up
    create_table :point_lots do |t|
      t.references :customer, null: false, foreign_key: true
      # 付与の元になった台帳行（移行ロットは台帳を持たない）
      t.references :point_transaction, foreign_key: { on_delete: :nullify }
      t.string :source_kind, null: false
      t.integer :granted_points, null: false
      t.integer :remaining_points, null: false
      t.date :expires_on, null: false

      t.timestamps
    end

    add_index :point_lots, %i[customer_id expires_on]
    add_index :point_lots, :expires_on, where: "remaining_points > 0",
              name: "index_point_lots_on_expires_on_with_remaining"
    add_check_constraint :point_lots, "granted_points > 0",
                         name: "point_lots_granted_points_positive"
    add_check_constraint :point_lots,
                         "remaining_points >= 0 AND remaining_points <= granted_points",
                         name: "point_lots_remaining_points_range"

    change_column_null :point_transactions, :order_number, true

    # 既存残高の移行: 顧客ごとに残高全額を1ロットとして、移行日（JST）から
    # 6か月有効にする。台帳は残高が変わらないため作らない
    execute <<~SQL
      INSERT INTO point_lots
        (customer_id, source_kind, granted_points, remaining_points, expires_on,
         created_at, updated_at)
      SELECT id, 'migration', point_balance, point_balance,
             ((now() AT TIME ZONE 'Asia/Tokyo')::date + INTERVAL '6 months')::date,
             now(), now()
      FROM customers
      WHERE point_balance > 0
    SQL
  end

  def down
    drop_table :point_lots
    execute "UPDATE point_transactions SET order_number = '-' WHERE order_number IS NULL"
    change_column_null :point_transactions, :order_number, false
  end
end
