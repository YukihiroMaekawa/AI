# frozen_string_literal: true

class CreateTicketApplicationsAndPerformances < ActiveRecord::Migration[8.1]
  def change
    change_table :sales_units, bulk: true do |t|
      t.string :sale_method, null: false, default: "first_come"
      t.datetime :application_starts_at
      t.datetime :application_ends_at
      t.datetime :draw_at
      t.datetime :payment_deadline_at
      t.integer :price
      t.string :target_audience
      t.datetime :lottery_drawn_at
      t.datetime :lottery_batch_started_at
    end
    add_check_constraint :sales_units, "sale_method IN ('lottery', 'first_come')",
                         name: "sales_units_sale_method_valid"
    add_check_constraint :sales_units, "price IS NULL OR price > 0",
                         name: "sales_units_price_positive"
    add_index :sales_units, [ :sale_method, :draw_at, :lottery_drawn_at ],
              name: "index_sales_units_for_lottery_schedule"

    create_table :performances do |t|
      t.references :tour, null: false, foreign_key: { on_delete: :restrict }
      t.references :venue, null: false, foreign_key: { on_delete: :restrict }
      t.string :code, null: false
      t.datetime :starts_at, null: false
      t.integer :ticket_capacity, null: false

      t.timestamps
    end
    add_index :performances, [ :tour_id, :code ], unique: true
    add_check_constraint :performances, "ticket_capacity > 0",
                         name: "performances_ticket_capacity_positive"

    create_table :ticket_applications do |t|
      t.references :sales_unit, null: false, foreign_key: { on_delete: :restrict }
      t.references :customer, null: false, foreign_key: { on_delete: :restrict }
      t.references :order, index: false, foreign_key: { on_delete: :restrict }
      t.string :status, null: false, default: "applying"
      t.integer :quantity, null: false
      t.datetime :payment_deadline_at, null: false
      t.datetime :payment_reminded_at
      t.text :companion_names

      t.timestamps
    end
    add_index :ticket_applications, [ :sales_unit_id, :customer_id ], unique: true
    add_index :ticket_applications, [ :status, :payment_deadline_at ]
    add_index :ticket_applications, :order_id, unique: true
    add_check_constraint :ticket_applications,
                         "status IN ('applying', 'won', 'lost', 'paid', 'expired')",
                         name: "ticket_applications_status_valid"
    add_check_constraint :ticket_applications, "quantity BETWEEN 1 AND 4",
                         name: "ticket_applications_quantity_valid"

    create_table :application_choices do |t|
      t.references :ticket_application, null: false,
                   foreign_key: { on_delete: :cascade }
      t.references :performance, null: false, foreign_key: { on_delete: :restrict }
      t.references :product_variant, null: false, foreign_key: { on_delete: :restrict }
      t.integer :priority, null: false
      t.integer :tax_rate, null: false, default: 10
      t.string :result, null: false, default: "pending"

      t.timestamps
    end
    add_index :application_choices, [ :ticket_application_id, :priority ], unique: true
    add_index :application_choices, [ :ticket_application_id, :performance_id ], unique: true,
              name: "index_application_choices_on_application_and_performance"
    add_index :application_choices, [ :performance_id, :result ]
    add_check_constraint :application_choices, "priority > 0",
                         name: "application_choices_priority_positive"
    add_check_constraint :application_choices, "tax_rate IN (8, 10)",
                         name: "application_choices_tax_rate_valid"
    add_check_constraint :application_choices, "result IN ('pending', 'won', 'lost')",
                         name: "application_choices_result_valid"
  end
end
