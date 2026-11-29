class AddWarehouseToProductStocksAndOrders < ActiveRecord::Migration[8.1]
  def up
    # 商品単位の在庫集計は「商品×倉庫」単位にする
    add_reference :product_stocks, :warehouse, foreign_key: true
    execute <<~SQL
      UPDATE product_stocks SET warehouse_id = (SELECT id FROM warehouses WHERE code = 'MAIN')
    SQL
    change_column_null :product_stocks, :warehouse_id, false
    remove_index :product_stocks, :product_id
    add_index :product_stocks, [ :product_id, :warehouse_id ], unique: true

    # 注文は引当時に倉庫が決まる（未引当は NULL）
    add_reference :orders, :warehouse, foreign_key: true
  end

  def down
    remove_reference :orders, :warehouse
    remove_index :product_stocks, [ :product_id, :warehouse_id ]
    add_index :product_stocks, :product_id, unique: true
    remove_reference :product_stocks, :warehouse
  end
end
