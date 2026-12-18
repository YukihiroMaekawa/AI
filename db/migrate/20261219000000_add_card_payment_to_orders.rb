# frozen_string_literal: true

# 注文のカード決済（Stripe Checkout、テスト環境前提）の状態を持つ。
# payment_status は未決済（unpaid）が既定で、既存注文はそのまま未決済になる。
# 決済セッション・PaymentIntent のIDと、検証済みの決済金額・決済日時を残す。
class AddCardPaymentToOrders < ActiveRecord::Migration[8.1]
  def change
    add_column :orders, :payment_status, :string, null: false, default: "unpaid"
    add_column :orders, :stripe_checkout_session_id, :string
    add_column :orders, :stripe_payment_intent_id, :string
    add_column :orders, :paid_amount, :integer
    add_column :orders, :paid_at, :datetime

    add_index :orders, :stripe_checkout_session_id, unique: true,
              where: "stripe_checkout_session_id IS NOT NULL",
              name: "index_orders_on_stripe_checkout_session_id"
    add_check_constraint :orders,
                         "payment_status IN ('unpaid', 'paid', 'failed')",
                         name: "orders_payment_status_valid"
    add_check_constraint :orders, "paid_amount IS NULL OR paid_amount >= 0",
                         name: "orders_paid_amount_non_negative"
  end
end
