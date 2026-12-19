# frozen_string_literal: true

# 請求管理（仕入先への支払い）。仕入先マスターに締め日を持たせ、
# 締め期間の仕入れ（完了した発注）を仕入先ごとに集計して
# 支払い通知として発行する。明細と金額は発行時点のスナップショット
# として保持し、発行後に仕入れが変わっても金額は変わらない。
# 同じ仕入先・同じ締め日の発行済み支払い通知は1件だけ
# （取消後は再発行できる）。
class CreateSupplierPaymentNotices < ActiveRecord::Migration[8.1]
  def change
    # 締め日（1〜31。31は末日として扱い、短い月は月末に寄せる）
    add_column :suppliers, :closing_day, :integer, null: false, default: 31
    add_check_constraint :suppliers, "closing_day BETWEEN 1 AND 31",
                         name: "suppliers_closing_day_valid"

    create_table :supplier_payment_notices do |t|
      t.string :number, null: false
      t.references :supplier, foreign_key: { on_delete: :nullify }
      t.string :supplier_code, null: false
      t.string :supplier_name, null: false
      # 発行時点の締め日と請求期間（period_to が締め日）
      t.integer :closing_day, null: false
      t.date :period_from, null: false
      t.date :period_to, null: false
      t.string :status, null: false, default: "issued"
      t.datetime :issued_at, null: false
      t.datetime :cancelled_at
      t.integer :amount_excluding_tax, null: false
      t.integer :tax_amount, null: false
      t.integer :amount_including_tax, null: false
      # 税率別内訳のスナップショット
      # [{ "tax_rate" => 10, "taxable_amount" => ..., "tax_amount" => ... }, ...]
      # 税額は発注ごとに税率別で端数処理済みのため、明細からは再計算しない
      t.jsonb :tax_breakdown, null: false, default: []

      t.timestamps
    end
    add_index :supplier_payment_notices, :number, unique: true
    add_index :supplier_payment_notices, %i[supplier_id period_to],
              unique: true,
              where: "status = 'issued' AND supplier_id IS NOT NULL",
              name: "index_payment_notices_on_supplier_and_period_issued"
    add_index :supplier_payment_notices, :period_to
    add_index :supplier_payment_notices, :status
    add_check_constraint :supplier_payment_notices,
                         "status IN ('issued', 'cancelled')",
                         name: "supplier_payment_notices_status_valid"
    add_check_constraint :supplier_payment_notices,
                         "closing_day BETWEEN 1 AND 31",
                         name: "supplier_payment_notices_closing_day_valid"
    add_check_constraint :supplier_payment_notices, "period_from <= period_to",
                         name: "supplier_payment_notices_period_valid"
    add_check_constraint :supplier_payment_notices,
                         "amount_including_tax = amount_excluding_tax + tax_amount",
                         name: "supplier_payment_notices_amounts_consistent"
    add_check_constraint :supplier_payment_notices,
                         "amount_excluding_tax >= 0 AND tax_amount >= 0",
                         name: "supplier_payment_notices_amounts_non_negative"

    create_table :supplier_payment_notice_lines do |t|
      t.references :supplier_payment_notice, null: false,
                   foreign_key: { on_delete: :cascade }
      t.references :purchase_order, foreign_key: { on_delete: :nullify }
      t.references :purchase_order_line, foreign_key: { on_delete: :nullify }
      t.string :order_number, null: false
      t.date :order_date, null: false
      t.string :warehouse_label, null: false
      t.string :product_code, null: false
      t.string :product_name, null: false
      t.string :sales_code, null: false
      t.string :sku, null: false
      t.string :color
      t.string :size
      t.integer :quantity, null: false
      t.integer :unit_price, null: false
      t.integer :tax_rate, null: false
      t.integer :amount_excluding_tax, null: false

      t.timestamps
    end
    add_check_constraint :supplier_payment_notice_lines, "quantity > 0",
                         name: "payment_notice_lines_quantity_positive"
    add_check_constraint :supplier_payment_notice_lines, "unit_price >= 0",
                         name: "payment_notice_lines_unit_price_non_negative"
    add_check_constraint :supplier_payment_notice_lines,
                         "amount_excluding_tax = quantity * unit_price",
                         name: "payment_notice_lines_amount_consistent"
  end
end
