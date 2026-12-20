# frozen_string_literal: true

class CreateTicketIssuances < ActiveRecord::Migration[8.1]
  def change
    create_table :ticket_issuances do |t|
      t.references :order_line, null: false, foreign_key: { on_delete: :cascade }
      t.string :issuance_method, null: false
      t.string :ticket_code, null: false
      t.datetime :issued_at, null: false
      t.timestamps
    end
    add_index :ticket_issuances, :ticket_code, unique: true
    add_check_constraint :ticket_issuances,
                         "issuance_method IN ('qr', 'convenience_store')",
                         name: "ticket_issuances_method_valid"
  end
end
