# frozen_string_literal: true

class CreateTruckCalls < ActiveRecord::Migration[8.1]
  def up
    create_table :truck_calls, if_not_exists: true do |t|
      t.references :user, foreign_key: { on_delete: :nullify }
      t.references :vehicle_terminal, foreign_key: { on_delete: :nullify }
      t.string :twilio_call_sid, null: false
      t.string :status, null: false
      t.datetime :started_at, null: false
      t.datetime :ended_at
      t.integer :duration_seconds

      t.timestamps
    end

    add_index :truck_calls, :twilio_call_sid, unique: true, if_not_exists: true
  end

  def down
    raise ActiveRecord::IrreversibleMigration,
          "This migration may have adopted a pre-existing truck_calls table"
  end
end
