# frozen_string_literal: true

# ポイント利用時のロット消費内訳。注文キャンセル時の返還で、
# 元のロットの有効期限へ戻すために、どのロットから何ポイント
# 消費したかを利用台帳（redeemed）に紐付けて記録する。
class CreatePointLotConsumptions < ActiveRecord::Migration[8.1]
  def change
    create_table :point_lot_consumptions do |t|
      t.references :point_transaction, null: false, foreign_key: true
      t.references :point_lot, null: false, foreign_key: true
      t.integer :points, null: false

      t.timestamps
    end
    add_index :point_lot_consumptions, %i[point_transaction_id point_lot_id],
              unique: true, name: "index_point_lot_consumptions_on_transaction_and_lot"
    add_check_constraint :point_lot_consumptions, "points > 0",
                         name: "point_lot_consumptions_points_positive"
  end
end
