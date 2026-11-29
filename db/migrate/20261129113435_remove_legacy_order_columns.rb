class RemoveLegacyOrderColumns < ActiveRecord::Migration[8.1]
  def up
    remove_index :allocations, column: [ :order_id, :stock_id ]
    remove_reference :allocations, :order, foreign_key: true
    add_index :allocations, [ :order_line_id, :stock_id ], unique: true

    remove_reference :orders, :product, foreign_key: true
    remove_column :orders, :quantity
  end

  def down
    add_column :orders, :quantity, :integer
    add_reference :orders, :product, foreign_key: true

    remove_index :allocations, column: [ :order_line_id, :stock_id ]
    add_reference :allocations, :order, foreign_key: true
    add_index :allocations, [ :order_id, :stock_id ], unique: true
  end
end
