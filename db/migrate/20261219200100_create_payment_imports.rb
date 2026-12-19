# frozen_string_literal: true

class CreatePaymentImports < ActiveRecord::Migration[8.1]
  def change
    create_table :payment_receipts do |t|
      t.string :unique_key, null: false
      t.string :payment_method, null: false
      t.string :order_number, null: false
      t.integer :amount, null: false
      t.datetime :received_at, null: false

      t.timestamps
    end
    add_index :payment_receipts, :unique_key, unique: true
    add_check_constraint :payment_receipts, "amount > 0",
                         name: "payment_receipts_amount_positive"
    add_check_constraint :payment_receipts,
                         "payment_method IN ('bank_transfer', 'cash_on_delivery', 'convenience_store')",
                         name: "payment_receipts_payment_method_valid"

    create_table :payment_import_files do |t|
      t.string :object_key, null: false
      t.string :payment_method, null: false
      t.references :batch_run, foreign_key: true

      t.timestamps
    end
    add_index :payment_import_files, :object_key, unique: true
    add_check_constraint :payment_import_files,
                         "payment_method IN ('bank_transfer', 'cash_on_delivery', 'convenience_store')",
                         name: "payment_import_files_payment_method_valid"

    create_table :payment_import_rows do |t|
      t.references :payment_import_file, null: false, foreign_key: true
      t.references :batch_run, null: false, foreign_key: true
      t.integer :line_number, null: false
      t.string :payment_method, null: false
      t.jsonb :raw_data, null: false, default: {}
      t.string :status, null: false, default: "pending"
      t.text :error_message
      t.references :payment_receipt, foreign_key: true

      t.timestamps
    end
    add_index :payment_import_rows, [ :payment_import_file_id, :line_number ],
              unique: true, name: "index_payment_import_rows_on_file_and_line"
    add_check_constraint :payment_import_rows,
                         "status IN ('pending', 'imported', 'failed')",
                         name: "payment_import_rows_status_valid"
    add_check_constraint :payment_import_rows,
                         "payment_method IN ('bank_transfer', 'cash_on_delivery', 'convenience_store')",
                         name: "payment_import_rows_payment_method_valid"
    add_check_constraint :payment_import_rows, "line_number > 1",
                         name: "payment_import_rows_line_number_positive"
  end
end
