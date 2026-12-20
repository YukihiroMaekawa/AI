# frozen_string_literal: true

class AddToursSalesUnitsAndProductPlanSalesUnit < ActiveRecord::Migration[8.1]
  def change
    create_table :tours do |t|
      t.string :code, null: false
      t.string :name, null: false

      t.timestamps
    end
    add_index :tours, :code, unique: true

    create_table :sales_units do |t|
      t.references :tour, null: false, foreign_key: { on_delete: :restrict }
      t.string :code, null: false
      t.string :name, null: false

      t.timestamps
    end
    add_index :sales_units, [ :tour_id, :code ], unique: true

    add_reference :product_plans, :sales_unit, foreign_key: { on_delete: :restrict }
  end
end
