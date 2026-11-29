class AddWarehouseToLocations < ActiveRecord::Migration[8.1]
  def up
    add_reference :locations, :warehouse, foreign_key: true

    # 既存ロケーションはすべてデフォルト倉庫に所属させる
    execute <<~SQL
      UPDATE locations SET warehouse_id = (SELECT id FROM warehouses WHERE code = 'MAIN')
    SQL
    change_column_null :locations, :warehouse_id, false

    # ロケーションコードの一意性は倉庫単位にする
    remove_index :locations, :code
    add_index :locations, [ :warehouse_id, :code ], unique: true
  end

  def down
    remove_index :locations, [ :warehouse_id, :code ]
    add_index :locations, :code, unique: true
    remove_reference :locations, :warehouse
  end
end
