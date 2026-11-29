class CreateAllocations < ActiveRecord::Migration[8.1]
  def change
    create_table :allocations do |t|
      t.references :order, null: false, foreign_key: true
      t.references :stock, null: false, foreign_key: true
      t.integer :quantity

      t.timestamps
    end
    add_index :allocations, [ :order_id, :stock_id ], unique: true
  end
end
