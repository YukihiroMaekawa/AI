class CreateShelves < ActiveRecord::Migration[8.1]
  def change
    create_table :shelves do |t|
      t.references :location, null: false, foreign_key: true
      t.string :code
      t.string :name

      t.timestamps
    end
    add_index :shelves, [ :location_id, :code ], unique: true
  end
end
