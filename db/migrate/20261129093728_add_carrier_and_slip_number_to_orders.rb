class AddCarrierAndSlipNumberToOrders < ActiveRecord::Migration[8.1]
  def change
    add_column :orders, :carrier, :string
    add_column :orders, :slip_number, :string
    add_index :orders, :slip_number, unique: true
  end
end
