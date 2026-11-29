class CreateOrderLines < ActiveRecord::Migration[8.1]
  def up
    create_table :order_lines do |t|
      t.references :order, null: false, foreign_key: true
      t.references :product, null: false, foreign_key: true
      t.integer :quantity, null: false

      t.timestamps
    end
    add_index :order_lines, [ :order_id, :product_id ], unique: true

    # 既存注文（1注文=1商品）から明細を1行ずつ作る
    execute <<~SQL
      INSERT INTO order_lines (order_id, product_id, quantity, created_at, updated_at)
      SELECT id, product_id, quantity, created_at, updated_at FROM orders
    SQL

    # 引当は注文ではなく明細にぶら下げる
    add_reference :allocations, :order_line, foreign_key: true
    execute <<~SQL
      UPDATE allocations
      SET order_line_id = order_lines.id
      FROM order_lines
      WHERE order_lines.order_id = allocations.order_id
    SQL
    change_column_null :allocations, :order_line_id, false
  end

  def down
    remove_reference :allocations, :order_line
    drop_table :order_lines
  end
end
