# frozen_string_literal: true

class ExpandProductsForTicketSales < ActiveRecord::Migration[8.1]
  def change
    create_table :artists do |t|
      t.string :code, null: false
      t.string :name, null: false
      t.timestamps
    end
    add_index :artists, :code, unique: true

    create_table :venues do |t|
      t.string :code, null: false
      t.string :name, null: false
      t.timestamps
    end
    add_index :venues, :code, unique: true

    add_reference :product_plans, :artist, foreign_key: true
    add_column :product_plans, :sales_type, :string, default: "standard", null: false
    add_column :product_plans, :ticket_issuance_method, :string
    add_check_constraint :product_plans, "sales_type IN ('standard', 'ticket')",
                         name: "product_plans_sales_type_valid"
    add_check_constraint :product_plans,
                         "ticket_issuance_method IS NULL OR " \
                         "ticket_issuance_method IN ('qr', 'paper', 'convenience_store')",
                         name: "product_plans_ticket_issuance_method_valid"
    add_check_constraint :product_plans,
                         "sales_type <> 'ticket' OR " \
                         "(artist_id IS NOT NULL AND ticket_issuance_method IS NOT NULL)",
                         name: "product_plans_ticket_details_required"
    add_check_constraint :product_plans, "sales_type = 'ticket' OR ticket_issuance_method IS NULL",
                         name: "product_plans_ticket_issuance_method_only_for_tickets"

    add_reference :products, :venue, foreign_key: true

    add_column :product_variants, :ticket_type, :string
    add_index :product_variants, [ :product_id, :ticket_type ], unique: true,
              where: "ticket_type IS NOT NULL",
              name: "index_product_variants_on_product_id_and_ticket_type"

    add_column :product_registries, :artist_ticket, :boolean, default: false, null: false
    change_column_null :product_registries, :category, true
    change_column_null :product_registries, :weight_grams, true
    change_column_null :product_registries, :packing_type, true
    change_column_null :product_registries, :packaging_size, true
  end
end
