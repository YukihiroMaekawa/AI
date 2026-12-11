# frozen_string_literal: true

# 発注（ヘッダー＋明細）と、商品マスターの既定仕入先を追加する。
# 発注は入庫予定とは別管理で、単価・税率まで持つ（金額は税抜単価×数量、
# 税額は税率ごとに切り捨て。計算ルールは PurchaseOrder が正）。
class CreatePurchaseOrders < ActiveRecord::Migration[8.1]
  def change
    create_table :purchase_orders do |t|
      t.string :order_number, null: false
      t.references :supplier, null: false, foreign_key: true
      t.references :warehouse, null: false, foreign_key: true
      t.date :order_date, null: false
      t.date :desired_delivery_date, null: false
      t.string :status, default: "draft", null: false

      t.timestamps
    end
    add_index :purchase_orders, :order_number, unique: true

    create_table :purchase_order_lines do |t|
      t.references :purchase_order, null: false, foreign_key: true
      t.references :product, null: false, foreign_key: true
      t.integer :quantity, null: false
      t.integer :unit_price, null: false
      t.integer :tax_rate, null: false

      t.timestamps
    end

    add_reference :products, :default_supplier, foreign_key: { to_table: :suppliers }
  end
end
