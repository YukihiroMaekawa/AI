# frozen_string_literal: true

class AddEthereumPaymentAddressToSuppliers < ActiveRecord::Migration[8.1]
  def change
    add_column :suppliers, :ethereum_payment_address, :string
  end
end
