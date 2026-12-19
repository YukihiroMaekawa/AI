# frozen_string_literal: true

# 在庫移動台帳。在庫数量が変わるたびに1行記録し、SKU・棚・ロット・
# 増減・理由・日時を一覧で追えるようにする。過去の移動は記録が無いため、
# このマイグレーション以降の移動から記録する（既存行への遡及はしない）。
# SKU・棚ラベル・ロット番号はスナップショットとして持ち、在庫行や
# マスターが削除されても台帳の表示が壊れないようにする。
class CreateStockMovements < ActiveRecord::Migration[8.1]
  def change
    create_table :stock_movements do |t|
      t.references :product_variant, foreign_key: { on_delete: :nullify }
      t.references :shelf, foreign_key: { on_delete: :nullify }
      t.string :sku, null: false
      t.string :product_label, null: false
      t.string :shelf_label, null: false
      t.string :lot_number
      t.date :expiry_date
      t.string :kind, null: false
      t.integer :quantity_delta, null: false
      t.integer :quantity_after, null: false
      t.string :reference_label

      t.timestamps
    end
    add_index :stock_movements, :created_at
    add_index :stock_movements, :kind
    add_check_constraint :stock_movements,
                         "kind IN ('inbound', 'inbound_cancellation', 'shipment', " \
                         "'return_restock', 'disposal', 'transfer_out', 'transfer_in', " \
                         "'registration', 'adjustment')",
                         name: "stock_movements_kind_valid"
    add_check_constraint :stock_movements, "quantity_delta <> 0",
                         name: "stock_movements_quantity_delta_non_zero"
    add_check_constraint :stock_movements, "quantity_after >= 0",
                         name: "stock_movements_quantity_after_non_negative"
  end
end
