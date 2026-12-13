# frozen_string_literal: true

# クーポン設定。クーポン本体（番号・定額/定率・期間・全顧客対象か）と、
# 対象顧客・クーポン商品への紐付け、商品マスターのクーポンフラグ、
# 注文明細へ確定したクーポンのスナップショットを持つ。
class CreateCoupons < ActiveRecord::Migration[8.1]
  def change
    add_column :products, :coupon, :boolean, default: false, null: false

    create_table :coupons do |t|
      t.string :code, null: false
      t.string :name, null: false
      t.string :discount_type, null: false
      t.integer :discount_value, null: false
      t.date :starts_on, null: false
      # 終了日が無いものは無期限
      t.date :ends_on
      t.boolean :all_customers, default: false, null: false
      t.timestamps
    end
    add_index :coupons, :code, unique: true
    add_check_constraint :coupons, "discount_value > 0",
                         name: "coupons_discount_value_positive"
    add_check_constraint :coupons,
                         "discount_type <> 'percentage' OR discount_value <= 100",
                         name: "coupons_percentage_at_most_100"
    add_check_constraint :coupons, "ends_on IS NULL OR ends_on >= starts_on",
                         name: "coupons_period_valid"

    create_table :coupon_customers do |t|
      t.references :coupon, null: false, foreign_key: true
      t.references :customer, null: false, foreign_key: true
      t.timestamps
    end
    add_index :coupon_customers, %i[coupon_id customer_id], unique: true

    create_table :product_coupons do |t|
      t.references :product, null: false, foreign_key: true
      t.references :coupon, null: false, foreign_key: true
      t.timestamps
    end
    add_index :product_coupons, %i[product_id coupon_id], unique: true

    # 注文登録時に確定したクーポンのスナップショット。クーポン本体が
    # 後から編集・削除されても注文金額は変わらない（単価スナップショットと同じ）。
    add_reference :order_lines, :coupon, foreign_key: { on_delete: :nullify }
    add_column :order_lines, :coupon_code, :string
    add_column :order_lines, :coupon_discount_type, :string
    add_column :order_lines, :coupon_discount_value, :integer
    add_column :order_lines, :coupon_discount_amount, :integer, default: 0, null: false
    add_check_constraint :order_lines, "coupon_discount_amount >= 0",
                         name: "order_lines_coupon_discount_non_negative"
  end
end
