class CreateProductStocks < ActiveRecord::Migration[8.1]
  def up
    create_table :product_stocks do |t|
      t.references :product, null: false, foreign_key: true, index: { unique: true }
      t.integer :quantity, null: false, default: 0
      t.integer :allocated_quantity, null: false, default: 0

      t.timestamps
    end

    # 既存の在庫（商品×ロケ棚）から商品単位の合計を埋める
    execute <<~SQL
      INSERT INTO product_stocks (product_id, quantity, allocated_quantity, created_at, updated_at)
      SELECT product_id, SUM(quantity), SUM(allocated_quantity), NOW(), NOW()
      FROM stocks
      GROUP BY product_id
    SQL
  end

  def down
    drop_table :product_stocks
  end
end
