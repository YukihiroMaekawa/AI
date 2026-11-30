class RemoveSlipNumberFromOrders < ActiveRecord::Migration[8.1]
  def change
    remove_index :orders, :slip_number
    remove_column :orders, :slip_number, :string
  end
end
