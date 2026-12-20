# frozen_string_literal: true

class CreateDriverWorkAndVehicleInspections < ActiveRecord::Migration[8.1]
  def change
    add_column :driver_sessions, :driving_started_at, :datetime

    create_table :driver_work_sessions do |t|
      t.references :driver, null: false, foreign_key: { on_delete: :restrict }
      t.references :vehicle_terminal, null: false, foreign_key: { on_delete: :restrict }
      t.datetime :started_at, null: false
      t.datetime :ended_at
      t.timestamps
    end
    add_index :driver_work_sessions, :driver_id, unique: true,
              where: "ended_at IS NULL", name: "index_active_driver_work_sessions"

    create_table :driver_work_breaks do |t|
      t.references :driver_work_session, null: false, foreign_key: { on_delete: :restrict }
      t.datetime :started_at, null: false
      t.datetime :ended_at
      t.timestamps
    end
    add_index :driver_work_breaks, :driver_work_session_id, unique: true,
              where: "ended_at IS NULL", name: "index_active_driver_work_breaks"

    create_table :vehicle_inspection_items do |t|
      t.string :name, null: false
      t.integer :position, null: false, default: 0
      t.boolean :active, null: false, default: true
      t.timestamps
    end
    add_index :vehicle_inspection_items, :position

    create_table :vehicle_inspections do |t|
      t.references :driver_work_session, null: false, index: { unique: true },
                   foreign_key: { on_delete: :restrict }
      t.datetime :checked_at, null: false
      t.timestamps
    end

    create_table :vehicle_inspection_results do |t|
      t.references :vehicle_inspection, null: false, foreign_key: { on_delete: :restrict }
      t.references :vehicle_inspection_item, null: false, foreign_key: { on_delete: :restrict }
      t.string :item_name, null: false
      t.boolean :passed, null: false
      t.text :note
      t.timestamps
    end
    add_index :vehicle_inspection_results,
              %i[vehicle_inspection_id vehicle_inspection_item_id],
              unique: true, name: "index_vehicle_inspection_results_on_inspection_and_item"
  end
end
