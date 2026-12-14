# frozen_string_literal: true

class AddSolanaPaymentAddressToSuppliers < ActiveRecord::Migration[8.1]
  def change
    add_column :suppliers, :solana_payment_address, :string
  end
end
