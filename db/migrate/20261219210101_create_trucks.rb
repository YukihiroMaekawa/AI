# frozen_string_literal: true

class CreateTrucks < ActiveRecord::Migration[8.1]
  def change
    return if table_exists?(:trucks)

    create_table :trucks do |t|
      t.string :vehicle_number, null: false
      t.string :registration_number, null: false
      t.string :vehicle_type, null: false
      t.decimal :capacity, precision: 10, scale: 2, null: false
      t.references :warehouse, null: false, foreign_key: { on_delete: :restrict }
      t.string :status, null: false
      t.date :inspection_due_on, null: false

      t.timestamps
    end

    add_index :trucks, :vehicle_number, unique: true
    add_index :trucks, :status
    add_index :trucks, :inspection_due_on
  end
end
