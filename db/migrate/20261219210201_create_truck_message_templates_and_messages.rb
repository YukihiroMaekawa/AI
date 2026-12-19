# frozen_string_literal: true

class CreateTruckMessageTemplatesAndMessages < ActiveRecord::Migration[8.1]
  def change
    add_column :driver_sessions, :stopped, :boolean, null: false, default: false

    create_table :admin_message_templates do |t|
      t.text :content, null: false
      t.boolean :active, null: false, default: true
      t.timestamps
    end

    create_table :driver_message_templates do |t|
      t.text :content, null: false
      t.boolean :active, null: false, default: true
      t.timestamps
    end

    create_table :truck_messages do |t|
      t.references :vehicle_terminal, null: false, foreign_key: true
      t.references :driver_session, foreign_key: { on_delete: :nullify }
      t.string :sender_type, null: false
      t.string :sender_name, null: false
      t.string :message_kind, null: false
      t.text :content, null: false
      t.timestamps
    end
    add_index :truck_messages, %i[vehicle_terminal_id created_at]
  end
end
