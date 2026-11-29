class CreateOrders < ActiveRecord::Migration[8.1]
  def change
    create_table :orders do |t|
      t.string :order_number
      t.references :product, null: false, foreign_key: true
      t.integer :quantity
      t.string :recipient_name
      t.text :recipient_address
      t.string :recipient_phone
      t.date :delivery_date
      t.string :status, default: "pending", null: false

      t.timestamps
    end
    add_index :orders, :order_number, unique: true
  end
end
