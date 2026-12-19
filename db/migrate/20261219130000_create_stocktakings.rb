# frozen_string_literal: true

# 棚卸し（倉庫単位）。開始時点の在庫を明細へスナップショットし、
# 実数を入力して差異を確認してから確定する。確定前は在庫に触らない。
# 明細はSKU・棚・ロットのスナップショットを持ち、在庫行やマスターが
# 削除されても棚卸しの記録として読めるようにする。
# あわせて在庫移動台帳の種別に「棚卸し」を追加する。
class CreateStocktakings < ActiveRecord::Migration[8.1]
  def up
    create_table :stocktakings do |t|
      t.references :warehouse, null: false, foreign_key: true
      t.string :status, null: false, default: "counting"
      t.datetime :completed_at
      t.datetime :cancelled_at

      t.timestamps
    end
    add_index :stocktakings, :status
    add_check_constraint :stocktakings,
                         "status IN ('counting', 'completed', 'cancelled')",
                         name: "stocktakings_status_valid"

    create_table :stocktaking_lines do |t|
      t.references :stocktaking, null: false, foreign_key: { on_delete: :cascade }
      t.references :stock, foreign_key: { on_delete: :nullify }
      t.references :product_variant, foreign_key: { on_delete: :nullify }
      t.references :shelf, foreign_key: { on_delete: :nullify }
      t.string :sku, null: false
      t.string :product_label, null: false
      t.string :shelf_label, null: false
      t.string :lot_number
      t.date :expiry_date
      t.integer :book_quantity, null: false
      t.integer :allocated_quantity, null: false, default: 0
      t.integer :counted_quantity

      t.timestamps
    end
    add_index :stocktaking_lines, %i[stocktaking_id stock_id],
              unique: true, where: "stock_id IS NOT NULL",
              name: "index_stocktaking_lines_on_stocktaking_and_stock"
    add_check_constraint :stocktaking_lines, "book_quantity >= 0",
                         name: "stocktaking_lines_book_quantity_non_negative"
    add_check_constraint :stocktaking_lines, "allocated_quantity >= 0",
                         name: "stocktaking_lines_allocated_quantity_non_negative"
    add_check_constraint :stocktaking_lines,
                         "counted_quantity IS NULL OR counted_quantity >= 0",
                         name: "stocktaking_lines_counted_quantity_non_negative"

    remove_check_constraint :stock_movements, name: "stock_movements_kind_valid"
    add_check_constraint :stock_movements,
                         "kind IN ('inbound', 'inbound_cancellation', 'shipment', " \
                         "'return_restock', 'disposal', 'transfer_out', 'transfer_in', " \
                         "'registration', 'adjustment', 'stocktaking')",
                         name: "stock_movements_kind_valid"
  end

  def down
    remove_check_constraint :stock_movements, name: "stock_movements_kind_valid"
    add_check_constraint :stock_movements,
                         "kind IN ('inbound', 'inbound_cancellation', 'shipment', " \
                         "'return_restock', 'disposal', 'transfer_out', 'transfer_in', " \
                         "'registration', 'adjustment')",
                         name: "stock_movements_kind_valid"
    drop_table :stocktaking_lines
    drop_table :stocktakings
  end
end
