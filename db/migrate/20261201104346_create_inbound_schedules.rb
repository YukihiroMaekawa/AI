class CreateInboundSchedules < ActiveRecord::Migration[8.1]
  def change
    create_table :inbound_schedules do |t|
      t.string :schedule_number, null: false
      t.references :supplier, null: false, foreign_key: true
      t.references :warehouse, null: false, foreign_key: true
      t.date :scheduled_date, null: false
      t.string :status, null: false, default: "pending"

      t.timestamps
    end
    add_index :inbound_schedules, :schedule_number, unique: true
  end
end
