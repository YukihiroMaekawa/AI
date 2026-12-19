# frozen_string_literal: true

class CreateVehicleTerminalsAndDrivers < ActiveRecord::Migration[8.1]
  def change
    create_table :vehicle_terminals do |t|
      t.string :terminal_code, null: false
      t.string :password_digest, null: false
      t.references :truck, null: false, foreign_key: true
      t.timestamps
    end
    add_index :vehicle_terminals, :terminal_code, unique: true

    create_table :drivers do |t|
      t.string :driver_code, null: false
      t.string :name, null: false
      t.string :phone
      t.timestamps
    end
    add_index :drivers, :driver_code, unique: true

    create_table :driver_sessions do |t|
      t.references :vehicle_terminal, null: false, foreign_key: true
      t.references :driver, null: false, foreign_key: true
      t.string :token_digest, null: false
      t.datetime :expires_at, null: false
      t.timestamps
    end
    add_index :driver_sessions, :token_digest, unique: true
    add_index :driver_sessions, :expires_at
  end
end
