# frozen_string_literal: true

require "rails_helper"

RSpec.describe Payments::ReconcileReceipt do
  def build_order(order_number:, payment_method: "bank_transfer")
    product = create_product(code: "PAY-#{order_number}", price: 1000, tax_rate: 10)
    create_order_with_line(order_number: order_number, product: product, quantity: 1,
                           payment_method: payment_method)
  end

  def build_receipt(order_number:, amount: 1100, payment_method: "bank_transfer")
    PaymentReceipt.new(
      unique_key: "receipt-#{order_number}",
      order_number: order_number,
      amount: amount,
      payment_method: payment_method,
      received_at: Time.current
    )
  end

  it "matches an order when payment method and inclusive total agree" do
    order = build_order(order_number: "PAY-MATCH")
    receipt = build_receipt(order_number: order.order_number)

    described_class.call(receipt: receipt)

    expect(receipt).to have_attributes(match_status: "matched", match_reason: nil)
  end

  it "leaves a receipt unmatched when the order does not exist" do
    receipt = build_receipt(order_number: "PAY-MISSING")

    described_class.call(receipt: receipt)

    expect(receipt).to have_attributes(match_status: "unmatched", match_reason: "order_not_found")
  end

  it "marks a receipt as mismatched when its amount differs" do
    build_order(order_number: "PAY-AMOUNT")
    receipt = build_receipt(order_number: "PAY-AMOUNT", amount: 1099)

    described_class.call(receipt: receipt)

    expect(receipt).to have_attributes(match_status: "mismatch", match_reason: "amount_mismatch")
  end

  it "marks a receipt as mismatched when the order was already manually paid" do
    order = build_order(order_number: "PAY-PAID")
    order.create_order_payment!(
      payment_method: "bank_transfer", amount: order.total_amount, received_at: Time.current
    )
    receipt = build_receipt(order_number: "PAY-PAID")

    described_class.call(receipt: receipt)

    expect(receipt).to have_attributes(match_status: "mismatch", match_reason: "already_paid")
  end

  it "marks a receipt as mismatched when its payment method differs" do
    build_order(order_number: "PAY-METHOD", payment_method: "convenience_store")
    receipt = build_receipt(order_number: "PAY-METHOD")

    described_class.call(receipt: receipt)

    expect(receipt).to have_attributes(
      match_status: "mismatch", match_reason: "payment_method_mismatch"
    )
  end

  it "does not treat an existing card payment as a manual payment" do
    order = build_order(order_number: "PAY-CARD-PAID", payment_method: "credit_card")
    order.create_order_payment!(
      payment_method: "credit_card", amount: order.total_amount, received_at: Time.current
    )
    receipt = build_receipt(order_number: "PAY-CARD-PAID")

    described_class.call(receipt: receipt)

    expect(receipt).to have_attributes(
      match_status: "mismatch", match_reason: "payment_method_mismatch"
    )
  end
end
