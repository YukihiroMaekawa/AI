# frozen_string_literal: true

class CreateAreasAndWarehouseAreas < ActiveRecord::Migration[8.1]
  def change
    create_table :areas do |t|
      t.string :name, null: false
      t.timestamps
    end
    add_index :areas, :name, unique: true

    create_table :area_components do |t|
      t.references :area, null: false, foreign_key: { on_delete: :cascade }
      t.string :prefecture, null: false
      t.string :municipality
      t.timestamps
    end
    add_index :area_components, [ :area_id, :prefecture, :municipality ],
              unique: true, name: "index_area_components_on_area_and_address"

    create_table :warehouse_areas do |t|
      t.references :warehouse, null: false, foreign_key: { on_delete: :cascade }
      t.references :area, null: false, foreign_key: { on_delete: :restrict }
      t.timestamps
    end
    add_index :warehouse_areas, [ :warehouse_id, :area_id ], unique: true
  end
end
