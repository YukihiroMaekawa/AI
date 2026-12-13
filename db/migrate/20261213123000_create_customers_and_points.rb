# frozen_string_literal: true

# 顧客マスターとポイント台帳を追加し、注文へ顧客を必須で紐付ける。
# 既存注文は移行用の既定顧客へ紐付けてから NOT NULL 化する。
class CreateCustomersAndPoints < ActiveRecord::Migration[8.1]
  def up
    create_table :customers do |t|
      t.string :code, null: false
      t.string :name, null: false
      t.text :address
      t.string :phone
      t.string :email
      t.integer :point_balance, default: 0, null: false

      t.timestamps
    end
    add_index :customers, :code, unique: true
    add_check_constraint :customers, "point_balance >= 0",
                         name: "customers_point_balance_non_negative"

    add_reference :orders, :customer, foreign_key: true
    add_column :orders, :used_points, :integer, default: 0, null: false
    add_column :orders, :earned_points, :integer, default: 0, null: false
    add_column :orders, :points_earned_at, :datetime
    add_column :orders, :points_refunded_at, :datetime
    add_check_constraint :orders, "used_points >= 0",
                         name: "orders_used_points_non_negative"
    add_check_constraint :orders, "earned_points >= 0",
                         name: "orders_earned_points_non_negative"

    if select_value("SELECT COUNT(*) FROM orders").to_i.positive?
      execute <<~SQL
        INSERT INTO customers (code, name, point_balance, created_at, updated_at)
        VALUES ('DEFAULT', '既定顧客', 0, CURRENT_TIMESTAMP, CURRENT_TIMESTAMP)
        ON CONFLICT (code) DO NOTHING
      SQL
      execute <<~SQL
        UPDATE orders
        SET customer_id = (SELECT id FROM customers WHERE code = 'DEFAULT')
        WHERE customer_id IS NULL
      SQL
    end
    change_column_null :orders, :customer_id, false

    create_table :point_transactions do |t|
      t.references :customer, null: false, foreign_key: true
      # 注文を物理削除しても台帳は残すため、注文番号をスナップショットで持つ
      t.references :order, foreign_key: { on_delete: :nullify }
      t.string :order_number, null: false
      t.string :kind, null: false
      t.integer :points, null: false
      t.integer :balance_after, null: false

      t.timestamps
    end
    add_index :point_transactions, %i[customer_id created_at]
    add_index :point_transactions, %i[order_id kind], unique: true,
              where: "order_id IS NOT NULL",
              name: "index_point_transactions_on_order_id_and_kind"
    add_check_constraint :point_transactions, "points > 0",
                         name: "point_transactions_points_positive"
    add_check_constraint :point_transactions, "balance_after >= 0",
                         name: "point_transactions_balance_after_non_negative"
  end

  def down
    drop_table :point_transactions
    remove_check_constraint :orders, name: "orders_earned_points_non_negative"
    remove_check_constraint :orders, name: "orders_used_points_non_negative"
    remove_column :orders, :points_refunded_at
    remove_column :orders, :points_earned_at
    remove_column :orders, :earned_points
    remove_column :orders, :used_points
    remove_reference :orders, :customer, foreign_key: true
    drop_table :customers
  end
end
