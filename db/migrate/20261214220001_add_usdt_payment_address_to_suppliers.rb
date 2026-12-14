class AddUsdtPaymentAddressToSuppliers < ActiveRecord::Migration[8.1]
  def change
    add_column :suppliers, :usdt_payment_address, :string
  end
end
