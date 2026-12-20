# frozen_string_literal: true

class TicketApplications::ConfirmPayment
  class InvalidStatus < StandardError; end

  PAYMENT_METHODS = Order::PAYMENT_METHODS.except("credit_card").freeze

  def self.call(application:, payment_method:, at: Time.current)
    new(application, payment_method, at).call
  end

  def initialize(application, payment_method, at)
    @application = application
    @payment_method = payment_method
    @at = at
  end

  def call
    application.with_lock do
      return application.order if application.status == "paid"
      raise InvalidStatus, "当選済みの申込だけ入金を登録できます" unless application.status == "won"
      raise InvalidStatus, "入金期限を過ぎています" if application.payment_deadline_at <= at
      raise InvalidStatus, "支払い方法が正しくありません" unless PAYMENT_METHODS.key?(payment_method)
      raise InvalidStatus, "当選公演またはチケット商品の設定が変更されています" unless
        application.winning_choice&.valid?

      order = build_order
      order.save!
      raise InvalidStatus, "販売価格が未設定です" unless order.total_amount&.positive?

      order.create_order_payment!(
        payment_method: payment_method,
        amount: order.total_amount,
        received_at: at
      )
      application.update!(status: "paid", order: order)
      order
    end
  end

  private

  attr_reader :application, :payment_method, :at

  def build_order
    choice = application.winning_choice
    variant = choice.product_variant
    customer = application.customer
    order = Order.new(
      order_number: "TKT-#{SecureRandom.hex(8).upcase}",
      customer: customer,
      recipient_name: customer.name,
      recipient_address: customer.address.presence || "チケット受取",
      recipient_phone: customer.phone,
      delivery_date: choice.performance.starts_at.to_date,
      payment_method: payment_method
    )
    order.order_lines.build(
      product_variant: variant,
      quantity: application.quantity,
      unit_price: application.sales_unit.price || variant.price,
      tax_rate: choice.tax_rate
    )
    order.ticket_application = application
    order
  end
end
