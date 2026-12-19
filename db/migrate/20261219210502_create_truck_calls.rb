# frozen_string_literal: true

class CreateTruckCalls < ActiveRecord::Migration[8.1]
  def change
    return if table_exists?(:truck_calls)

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
