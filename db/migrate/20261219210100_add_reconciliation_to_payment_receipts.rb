# frozen_string_literal: true

class AddReconciliationToPaymentReceipts < ActiveRecord::Migration[8.1]
  def change
    add_column :payment_receipts, :match_status, :string, null: false, default: "unmatched"
    add_column :payment_receipts, :match_reason, :string
    add_check_constraint :payment_receipts,
                         "match_status IN ('matched', 'unmatched', 'mismatch')",
                         name: "payment_receipts_match_status_valid"
    add_check_constraint :payment_receipts,
                         "match_reason IS NULL OR match_reason IN " \
                         "('order_not_found', 'already_paid', 'amount_mismatch', " \
                         "'payment_method_mismatch')",
                         name: "payment_receipts_match_reason_valid"
  end
end
