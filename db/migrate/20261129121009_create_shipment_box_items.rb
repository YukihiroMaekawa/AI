class CreateShipmentBoxItems < ActiveRecord::Migration[8.1]
  def change
    create_table :shipment_box_items do |t|
      t.references :shipment_box, null: false, foreign_key: true
      t.references :allocation, null: false, foreign_key: true
      t.integer :quantity

      t.timestamps
    end
  end
end
