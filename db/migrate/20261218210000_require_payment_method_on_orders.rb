# frozen_string_literal: true

# 注文の支払い方法を必須にする。
# 支払い方法の追加（20261218200000）より前に登録された注文は未設定（null）
# のため、NOT NULL 化の前にクレジットカードへ寄せる。未リリースのシステムで
# 既存行は開発・デモデータであり、実際の決済記録ではないため、
# 最も一般的な支払い方法を既定として埋める。
class RequirePaymentMethodOnOrders < ActiveRecord::Migration[8.1]
  PAYMENT_METHODS_SQL =
    "('credit_card', 'bank_transfer', 'cash_on_delivery', 'convenience_store')"

  def up
    execute "UPDATE orders SET payment_method = 'credit_card' WHERE payment_method IS NULL"
    change_column_null :orders, :payment_method, false
    remove_check_constraint :orders, name: "orders_payment_method_valid"
    add_check_constraint :orders,
                         "payment_method IN #{PAYMENT_METHODS_SQL}",
                         name: "orders_payment_method_valid"
  end

  def down
    remove_check_constraint :orders, name: "orders_payment_method_valid"
    add_check_constraint :orders,
                         "payment_method IS NULL OR payment_method IN #{PAYMENT_METHODS_SQL}",
                         name: "orders_payment_method_valid"
    change_column_null :orders, :payment_method, true
    # up で埋めたクレジットカードは、元の未設定と区別できないため戻さない
  end
end
