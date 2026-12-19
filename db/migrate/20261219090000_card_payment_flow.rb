# frozen_string_literal: true

# クレジットカード決済を一般的な流れへ変更する。
# 注文時はカード登録（Checkout setup）＋1円与信→取り消し、出庫完了後に
# バッチで注文金額を決済する。カードの保存先（Stripe Customer /
# PaymentMethod）と与信日時を注文に持ち、クレカのやり取りは
# card_payment_histories、入金済みの記録は order_payments に残す。
# 入金データは入金済みのみ（未入金の行は作らない）。
class CardPaymentFlow < ActiveRecord::Migration[8.1]
  def change
    rename_column :orders, :stripe_checkout_session_id, :stripe_setup_session_id
    add_column :orders, :stripe_customer_id, :string
    add_column :orders, :stripe_payment_method_id, :string
    add_column :orders, :card_authorized_at, :datetime

    create_table :order_payments do |t|
      t.references :order, null: false, foreign_key: true, index: { unique: true }
      t.string :payment_method, null: false
      t.integer :amount, null: false
      t.datetime :received_at, null: false
      t.string :stripe_payment_intent_id

      t.timestamps
    end
    add_check_constraint :order_payments,
                         "payment_method IN ('credit_card', 'bank_transfer', " \
                         "'cash_on_delivery', 'convenience_store')",
                         name: "order_payments_payment_method_valid"
    add_check_constraint :order_payments, "amount > 0",
                         name: "order_payments_amount_positive"

    create_table :card_payment_histories do |t|
      t.references :order, null: false, foreign_key: true
      t.string :kind, null: false
      t.string :status, null: false
      t.integer :amount, null: false
      t.string :stripe_payment_intent_id
      t.string :message

      t.timestamps
    end
    add_check_constraint :card_payment_histories,
                         "kind IN ('authorization', 'authorization_cancellation', 'charge')",
                         name: "card_payment_histories_kind_valid"
    add_check_constraint :card_payment_histories,
                         "status IN ('succeeded', 'failed')",
                         name: "card_payment_histories_status_valid"
    add_check_constraint :card_payment_histories, "amount >= 0",
                         name: "card_payment_histories_amount_non_negative"
  end
end
