# frozen_string_literal: true

class AddPackagingSizeAndCreateTruckCalls < ActiveRecord::Migration[8.1]
  def change
    add_column :product_registries, :packaging_size, :integer, null: false, default: 100
    add_check_constraint :product_registries, "packaging_size IN (80, 100, 200)",
                         name: "product_registries_packaging_size_valid"

    create_table :truck_calls do |t|
      t.references :user, foreign_key: { on_delete: :nullify }
      t.references :vehicle_terminal, foreign_key: { on_delete: :nullify }
      t.string :twilio_call_sid, null: false
      t.string :status, null: false
      t.datetime :started_at, null: false
      t.datetime :ended_at
      t.integer :duration_seconds

      t.timestamps
    end
    add_index :truck_calls, :twilio_call_sid, unique: true
  end
end
