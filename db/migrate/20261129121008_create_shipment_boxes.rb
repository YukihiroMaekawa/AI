class CreateShipmentBoxes < ActiveRecord::Migration[8.1]
  def change
    create_table :shipment_boxes do |t|
      t.references :order, null: false, foreign_key: true
      t.integer :sequence, null: false
      t.string :delivery_type, null: false
      t.string :slip_number, null: false
      t.string :status, null: false, default: "packed"
      t.datetime :shipped_at

      t.timestamps
    end
    add_index :shipment_boxes, :slip_number, unique: true
    add_index :shipment_boxes, [ :order_id, :sequence ], unique: true
  end
end
