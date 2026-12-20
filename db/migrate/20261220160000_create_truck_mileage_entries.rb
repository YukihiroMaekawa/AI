# frozen_string_literal: true

class CreateTruckMileageEntries < ActiveRecord::Migration[8.1]
  def change
    create_table :truck_mileage_entries do |t|
      t.references :truck, null: false, foreign_key: { on_delete: :restrict }
      t.date :mileage_date, null: false
      t.string :entry_type, null: false
      t.decimal :distance_km, precision: 12, scale: 3, null: false
      t.text :note

      t.timestamps
    end

    add_check_constraint :truck_mileage_entries, "entry_type IN ('initial', 'tracking', 'adjustment')",
                         name: "truck_mileage_entries_entry_type"
    add_check_constraint :truck_mileage_entries, "distance_km >= 0 OR entry_type = 'adjustment'",
                         name: "truck_mileage_entries_distance"
    add_index :truck_mileage_entries, %i[truck_id mileage_date]
    add_index :truck_mileage_entries, :truck_id, unique: true,
              where: "entry_type = 'initial'", name: "index_truck_mileage_initial_once"
    add_index :truck_mileage_entries, %i[truck_id mileage_date], unique: true,
              where: "entry_type = 'tracking'", name: "index_truck_mileage_tracking_once_per_day"
  end
end
