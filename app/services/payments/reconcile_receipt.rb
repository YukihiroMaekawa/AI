# frozen_string_literal: true

# 入金データと注文を照合し、表示用の状態と理由を入金データへ設定する。
class Payments::ReconcileReceipt
  def self.call(receipt:)
    new(receipt).call
  end

  def initialize(receipt)
    @receipt = receipt
  end

  def call
    return assign("unmatched", "order_not_found") unless order
    return assign("mismatch", "already_paid") if manually_paid?
    return assign("mismatch", "payment_method_mismatch") unless payment_method_matches?
    return assign("mismatch", "amount_mismatch") unless amount_matches?

    assign("matched", nil)
  end

  private

  attr_reader :receipt

  def order
    @order ||= receipt.order
  end

  def manually_paid?
    order.order_payment.present? && order.order_payment.payment_method != "credit_card"
  end

  def payment_method_matches?
    order.payment_method == receipt.payment_method
  end

  def amount_matches?
    order.total_amount.present? && order.total_amount == receipt.amount
  end

  def assign(status, reason)
    receipt.assign_attributes(match_status: status, match_reason: reason)
  end
end
