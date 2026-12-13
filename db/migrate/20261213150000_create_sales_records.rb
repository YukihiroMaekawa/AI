# frozen_string_literal: true

# 売上管理: 注文の出荷完了時に注文明細単位で売上データを計上する。
# 返品時はマイナス計上（kind=return）し、集計は純額で見る。
# 注文・明細・商品は後から編集・削除されても集計が壊れないよう、
# 注文番号・商品コード・商品名をスナップショットで持ち、FKは nullify にする。
# 二重計上は部分一意インデックスで防ぐ（売上は明細ごとに1行、
# 返品は返品記録×明細ごとに1行）。
class CreateSalesRecords < ActiveRecord::Migration[8.1]
  def change
    create_table :sales_records do |t|
      t.date :sale_date, null: false
      t.string :kind, null: false
      t.references :customer, null: false, foreign_key: true
      t.references :order, foreign_key: { on_delete: :nullify }
      t.string :order_number, null: false
      t.references :order_line, foreign_key: { on_delete: :nullify }
      t.references :product, foreign_key: { on_delete: :nullify }
      t.string :product_code, null: false
      t.string :product_name, null: false
      t.references :shipment_return, foreign_key: { on_delete: :cascade }
      t.integer :quantity, null: false
      t.integer :unit_price, null: false
      t.integer :tax_rate, null: false
      t.integer :amount_excluding_tax, null: false
      t.integer :tax_amount, null: false
      t.integer :amount_including_tax, null: false

      t.timestamps
    end

    add_index :sales_records, :sale_date
    add_index :sales_records, %i[customer_id sale_date]
    add_index :sales_records, %i[product_id sale_date]
    add_index :sales_records, :order_line_id, unique: true,
              where: "kind = 'sale' AND order_line_id IS NOT NULL",
              name: "index_sales_records_on_sale_order_line"
    add_index :sales_records, %i[shipment_return_id order_line_id], unique: true,
              where: "kind = 'return' AND shipment_return_id IS NOT NULL AND order_line_id IS NOT NULL",
              name: "index_sales_records_on_return_and_order_line"

    add_check_constraint :sales_records, "kind IN ('sale', 'return')",
                         name: "sales_records_kind_valid"
    add_check_constraint :sales_records,
                         "(kind = 'sale' AND quantity > 0) OR (kind = 'return' AND quantity < 0)",
                         name: "sales_records_quantity_sign"
    add_check_constraint :sales_records,
                         "amount_including_tax = amount_excluding_tax + tax_amount",
                         name: "sales_records_amount_consistency"
  end
end
