# frozen_string_literal: true

class AddSeatManagement < ActiveRecord::Migration[8.1]
  def change
    create_table :seats do |t|
      t.references :venue, null: false, foreign_key: true
      t.string :seat_type, null: false, limit: 80
      t.integer :row_number, null: false
      t.integer :seat_number, null: false
      t.timestamps
    end
    add_index :seats, %i[venue_id seat_type row_number seat_number], unique: true,
              name: "index_seats_on_venue_type_row_number"
    add_check_constraint :seats, "row_number > 0 AND seat_number > 0",
                         name: "seats_row_and_number_positive"

    add_column :sales_units, :seat_type_selection_enabled, :boolean, null: false, default: false
    add_column :application_choices, :seat_type, :string, limit: 80
    add_reference :ticket_issuances, :performance, foreign_key: true
    add_reference :ticket_issuances, :seat, foreign_key: true
    add_index :ticket_issuances, %i[performance_id seat_id], unique: true,
              where: "performance_id IS NOT NULL AND seat_id IS NOT NULL",
              name: "index_ticket_issuances_on_performance_and_seat"
    add_check_constraint :ticket_issuances,
                         "(performance_id IS NULL AND seat_id IS NULL) OR " \
                         "(performance_id IS NOT NULL AND seat_id IS NOT NULL)",
                         name: "ticket_issuances_seat_and_performance_present_together"
  end
end
