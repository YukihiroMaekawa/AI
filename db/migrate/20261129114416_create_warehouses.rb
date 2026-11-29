class CreateWarehouses < ActiveRecord::Migration[8.1]
  def up
    create_table :warehouses do |t|
      t.string :code, null: false
      t.string :name, null: false

      t.timestamps
    end
    add_index :warehouses, :code, unique: true

    # 既存ロケーションの移行先としてデフォルト倉庫を用意する
    execute <<~SQL
      INSERT INTO warehouses (code, name, created_at, updated_at)
      VALUES ('MAIN', 'メイン倉庫', NOW(), NOW())
    SQL
  end

  def down
    drop_table :warehouses
  end
end
