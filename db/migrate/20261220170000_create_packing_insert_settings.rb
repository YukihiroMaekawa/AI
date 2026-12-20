# frozen_string_literal: true

class CreatePackingInsertSettings < ActiveRecord::Migration[8.1]
  def change
    add_column :product_registries, :insert_item, :boolean, null: false, default: false

    create_table :packing_insert_settings do |t|
      t.string :target_type, null: false
      t.references :product, foreign_key: true
      t.references :product_plan, foreign_key: true
      t.references :customer, foreign_key: true
      t.date :starts_on
      t.date :ends_on
      t.timestamps

      t.check_constraint "target_type IN ('all_orders', 'product', 'product_plan', 'customer')",
                         name: "packing_insert_settings_target_type_valid"
      t.check_constraint "starts_on IS NULL OR ends_on IS NULL OR ends_on >= starts_on",
                         name: "packing_insert_settings_period_valid"
    end

    create_table :packing_insert_setting_items do |t|
      t.references :packing_insert_setting, null: false, foreign_key: true,
                   index: { name: "idx_packing_insert_items_setting" }
      t.references :product_registry, null: false, foreign_key: true
      t.integer :quantity, null: false
      t.timestamps

      t.index [ :packing_insert_setting_id, :product_registry_id ],
              name: "idx_packing_insert_items_registry"
      t.check_constraint "quantity > 0", name: "packing_insert_setting_items_quantity_positive"
    end

    create_table :shipment_box_inserts do |t|
      t.references :shipment_box, null: false, foreign_key: true
      t.references :order, null: false, foreign_key: true
      t.references :product_registry, null: false, foreign_key: true
      t.integer :quantity, null: false
      t.timestamps

      t.index [ :shipment_box_id, :order_id, :product_registry_id ], unique: true,
              name: "idx_shipment_box_inserts_unique"
      t.check_constraint "quantity > 0", name: "shipment_box_inserts_quantity_positive"
    end
  end
end
