class CreateProducts < ActiveRecord::Migration[8.1]
  def change
    create_table :products do |t|
      t.string :code
      t.string :name
      t.string :category
      t.integer :weight_grams
      t.string :packing_type

      t.timestamps
    end
    add_index :products, :code, unique: true
  end
end
