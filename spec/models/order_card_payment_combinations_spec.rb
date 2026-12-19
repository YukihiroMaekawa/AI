# frozen_string_literal: true

require "rails_helper"

# C2: バッチ決済の可否は 支払い方法 × 決済状態 × 注文ステータス ×
# カード登録有無 × 金額（未確定・最小金額未満・通常）の全組み合わせで
# 固定する。決済済み注文の保護（編集・削除・キャンセル不可）と、
# 入金データが成功時のみ作られることもここで固定する。
RSpec.describe "Order card payment combinations" do
  # 金額の種類 => [単価, 決済できるか（他条件が揃った場合）]
  AMOUNTS = {
    unpriced: [ nil, false ],
    below_minimum: [ 10, false ], # 税込11円 < 最小50円
    normal: [ 1000, true ]        # 税込1,100円
  }.freeze

  FULLY_SHIPPED = %w[shipped partially_returned fully_returned].freeze

  def build_order(order_number:, price:, **attrs)
    variant = create_product(code: "C2-#{order_number}", price: price, tax_rate: 10)
    create_order_with_line(order_number: order_number, product: variant, quantity: 1, **attrs)
  end

  it "card_chargeable? covers every combination" do
    serial = 0
    %w[credit_card bank_transfer].each do |payment_method|
      %w[unpaid paid failed].each do |payment_status|
        Order::STATUSES.each_key do |status|
          [ true, false ].each do |card_registered|
            AMOUNTS.each do |amount_kind, (price, amount_ok)|
              serial += 1
              order = build_order(
                order_number: "ORD-C2-#{serial}", price: price,
                payment_method: payment_method, status: status
              )
              order.update_columns(
                payment_status: payment_status,
                stripe_customer_id: card_registered ? "cus_test" : nil,
                stripe_payment_method_id: card_registered ? "pm_test" : nil
              )

              expected = payment_method == "credit_card" && payment_status == "unpaid" &&
                         FULLY_SHIPPED.include?(status) && card_registered && amount_ok
              expect(order.card_chargeable?).to eq(expected),
                "#{payment_method}/#{payment_status}/#{status}/card=#{card_registered}/" \
                "#{amount_kind} は #{expected} のはず"
              expect(order.card_charge_unavailable_reason.nil?).to eq(expected)
            end
          end
        end
      end
    end
  end

  it "card_charge_targets picks only fully shipped unpaid registered credit-card orders" do
    target = build_order(order_number: "ORD-C2-T1", price: 1000, status: "shipped")
    target.update!(stripe_customer_id: "cus_test", stripe_payment_method_id: "pm_test")
    partial = build_order(order_number: "ORD-C2-T2", price: 1000, status: "partially_shipped")
    partial.update!(stripe_customer_id: "cus_test", stripe_payment_method_id: "pm_test")
    failed = build_order(order_number: "ORD-C2-T3", price: 1000, status: "shipped")
    failed.update!(stripe_customer_id: "cus_test", stripe_payment_method_id: "pm_test",
                   payment_status: :failed)

    expect(Order.card_charge_targets).to include(target)
    expect(Order.card_charge_targets).not_to include(partial, failed)
  end

  it "card_payment_status_label follows registration and authorization progress" do
    order = build_order(order_number: "ORD-C2-L1", price: 1000, payment_method: "bank_transfer")
    expect(order.card_payment_status_label).to eq("対象外")

    order = build_order(order_number: "ORD-C2-L2", price: 1000)
    expect(order.card_payment_status_label).to eq("カード未登録")
    order.update!(stripe_customer_id: "cus_test", stripe_payment_method_id: "pm_test")
    expect(order.card_payment_status_label).to eq("カード登録済み")
    order.update!(card_authorized_at: Time.current)
    expect(order.card_payment_status_label).to eq("与信済み")
    order.update!(payment_status: :failed)
    expect(order.card_payment_status_label).to eq("決済失敗")
    order.update!(payment_status: :paid)
    expect(order.card_payment_status_label).to eq("決済済み")
  end

  it "mark_card_payment_paid! creates the payment receipt only on success" do
    order = build_order(order_number: "ORD-C2-R1", price: 1000, status: "shipped")

    expect(order.mark_card_payment_paid!(amount: 999, payment_intent_id: "pi_ng")).to be(false)
    expect(order.reload.payment_status).to eq("unpaid")
    expect(order.order_payment).to be_nil

    expect(order.mark_card_payment_paid!(amount: 1100, payment_intent_id: "pi_ok")).to be(true)
    expect(order.reload.payment_status).to eq("paid")
    receipt = order.order_payment
    expect(receipt.payment_method).to eq("credit_card")
    expect(receipt.amount).to eq(1100)
    expect(receipt.received_at).to be_present
    expect(receipt.stripe_payment_intent_id).to eq("pi_ok")

    # 再送・二重実行でも入金データは1件のまま
    expect(order.mark_card_payment_paid!(amount: 1100, payment_intent_id: "pi_ok")).to be(true)
    expect(OrderPayment.where(order: order).count).to eq(1)
  end

  it "mark_card_payment_failed! does not create a payment receipt" do
    order = build_order(order_number: "ORD-C2-R2", price: 1000, status: "shipped")

    expect(order.mark_card_payment_failed!).to be(true)
    expect(order.reload.payment_status).to eq("failed")
    expect(order.order_payment).to be_nil
  end

  it "paid orders cannot be edited, deleted, or cancelled" do
    order = build_order(order_number: "ORD-C2-P1", price: 1000)
    order.update!(payment_status: :paid, paid_amount: 1100, paid_at: Time.current)

    expect(order.editable?).to be(false)
    expect(order.deletable?).to be(false)
    expect(order.cancel!).to be(false)
    expect(order.reload.status).to eq("pending")
    expect {
      order.update_with_lines({ recipient_name: "変更" },
                              [ { product_variant_id: order.order_lines.first.product_variant_id,
                                  quantity: 1 } ])
    }.to raise_error(ActiveRecord::RecordInvalid)
    expect(order.update(payment_method: "bank_transfer")).to be(false)
  end

  it "changing the payment method clears the registered card" do
    order = build_order(order_number: "ORD-C2-S1", price: 1000)
    order.update!(stripe_customer_id: "cus_test", stripe_payment_method_id: "pm_test",
                  stripe_setup_session_id: "cs_test_stale",
                  card_authorized_at: Time.current)

    order.update!(payment_method: "bank_transfer")

    order.reload
    expect(order.stripe_customer_id).to be_nil
    expect(order.stripe_payment_method_id).to be_nil
    expect(order.stripe_setup_session_id).to be_nil
    expect(order.card_authorized_at).to be_nil
    expect(order.payment_status).to eq("unpaid")
  end

  it "editing lines keeps the registered card" do
    order = build_order(order_number: "ORD-C2-S2", price: 1000)
    order.update!(stripe_customer_id: "cus_test", stripe_payment_method_id: "pm_test")

    order.update_with_lines({},
                            [ { product_variant_id: order.order_lines.first.product_variant_id,
                                quantity: 2 } ])

    expect(order.reload.card_registered?).to be(true)
  end
end

RSpec.describe "Order card registration reasons" do
  def build_order(order_number:, **attrs)
    variant = create_product(code: "REGX-#{order_number}", price: 1000, tax_rate: 10)
    create_order_with_line(order_number: order_number, product: variant, quantity: 1, **attrs)
  end

  it "explains every registration-unavailable branch" do
    bank = build_order(order_number: "ORD-REGX-1", payment_method: "bank_transfer")
    expect(bank.card_registration_unavailable_reason).to include("クレジットカード")
    expect(bank.card_registration_required?).to be(false)

    paid = build_order(order_number: "ORD-REGX-2")
    paid.update!(payment_status: :paid)
    expect(paid.card_registration_unavailable_reason).to include("決済済み")

    cancelled = build_order(order_number: "ORD-REGX-3", status: "cancelled")
    expect(cancelled.card_registration_unavailable_reason).to include("キャンセル")

    registered = build_order(order_number: "ORD-REGX-4")
    registered.update!(stripe_customer_id: "cus_test", stripe_payment_method_id: "pm_test")
    expect(registered.card_registration_unavailable_reason).to include("登録済み")

    fresh = build_order(order_number: "ORD-REGX-5")
    expect(fresh.card_registration_unavailable_reason).to be_nil
    expect(fresh.card_registration_required?).to be(true)
  end

  it "serializer returns the receipt for a paid order with a receipt row" do
    order = build_order(order_number: "ORD-REGX-7")
    order.mark_card_payment_paid!(amount: 1100, payment_intent_id: "pi_receipt")

    receipt = OrderSerializer.new(order.reload).base[:order_payment]
    expect(receipt[:amount]).to eq(1100)
    expect(receipt[:payment_method_label]).to eq("クレジットカード")
  end

  it "serializer returns no receipt for a paid order without a receipt row" do
    order = build_order(order_number: "ORD-REGX-6")
    order.update!(payment_status: :paid, paid_amount: 1100, paid_at: Time.current)

    expect(OrderSerializer.new(order).base[:order_payment]).to be_nil
  end
end
