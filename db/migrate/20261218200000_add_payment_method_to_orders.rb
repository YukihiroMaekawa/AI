# frozen_string_literal: true

# 注文に支払い方法を追加する。既存注文は未設定（null）のままにし、
# 画面では「未設定」と表示する。実際の決済処理は今回の範囲外で、
# 項目として持たせるだけにする。
class AddPaymentMethodToOrders < ActiveRecord::Migration[8.1]
  def change
    add_column :orders, :payment_method, :string
    add_check_constraint :orders,
                         "payment_method IS NULL OR payment_method IN " \
                         "('credit_card', 'bank_transfer', 'cash_on_delivery', 'convenience_store')",
                         name: "orders_payment_method_valid"
  end
end
