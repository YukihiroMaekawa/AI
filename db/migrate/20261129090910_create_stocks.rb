class CreateStocks < ActiveRecord::Migration[8.1]
  def change
    create_table :stocks do |t|
      t.references :product, null: false, foreign_key: true
      t.references :shelf, null: false, foreign_key: true
      t.integer :quantity

      t.timestamps
    end
    add_index :stocks, [ :product_id, :shelf_id ], unique: true
  end
end
