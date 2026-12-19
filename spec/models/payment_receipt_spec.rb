# frozen_string_literal: true

require "rails_helper"

RSpec.describe PaymentReceipt do
  subject(:receipt) do
    described_class.new(
      unique_key: "receipt-001",
      payment_method: "bank_transfer",
      order_number: "ORDER-001",
      amount: 1500,
      received_at: Time.zone.parse("2026-12-01 10:00")
    )
  end

  it "accepts a receipt without an associated order" do
    expect(receipt).to be_valid
    expect(receipt).not_to respond_to(:order)
  end

  it "requires a positive integer amount and an external-payment method" do
    [ 0, -1, 1.5, described_class::MAX_AMOUNT + 1 ].each do |amount|
      receipt.amount = amount
      expect(receipt).not_to be_valid
    end
    receipt.amount = 1500
    receipt.payment_method = "credit_card"
    expect(receipt).not_to be_valid
  end
end
