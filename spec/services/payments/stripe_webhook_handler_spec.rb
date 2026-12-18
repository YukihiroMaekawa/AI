# frozen_string_literal: true

require "rails_helper"
require "openssl"

# Stripe Webhook 受信。署名検証と、金額一致時のみ決済済みにする
# 反映ルールを固定する（お金の処理のため金額の組み合わせを含む）。
RSpec.describe Payments::StripeWebhookHandler do
  SECRET = "whsec_test_dummy"

  def build_order(order_number:, session_id: "cs_test_1", **attrs)
    variant = create_product(code: "WH-#{order_number}", price: 1000, tax_rate: 10)
    order = create_order_with_line(order_number: order_number, product: variant,
                                   quantity: 1, **attrs)
    order.update!(stripe_checkout_session_id: session_id) if session_id
    order
  end

  def payload_for(type:, order:, amount: 1100, payment_status: "paid", session_id: "cs_test_1")
    JSON.generate(
      type: type,
      data: { object: {
        id: session_id, payment_status: payment_status, amount_total: amount,
        payment_intent: "pi_test_1",
        metadata: { order_number: order.order_number }
      } }
    )
  end

  def signature_for(payload, secret: SECRET, timestamp: Time.current.to_i)
    digest = OpenSSL::HMAC.hexdigest("SHA256", secret, "#{timestamp}.#{payload}")
    "t=#{timestamp},v1=#{digest}"
  end

  def call_handler(payload, signature: signature_for(payload), secret: SECRET)
    described_class.call(payload: payload, signature: signature, secret: secret)
  end

  it "marks the order paid on checkout.session.completed with a matching amount" do
    order = build_order(order_number: "ORD-WH-1")

    result = call_handler(payload_for(type: "checkout.session.completed", order: order))

    expect(result.success?).to be(true)
    order.reload
    expect(order.payment_status).to eq("paid")
    expect(order.paid_amount).to eq(1100)
    expect(order.paid_at).to be_present
    expect(order.stripe_payment_intent_id).to eq("pi_test_1")
  end

  it "does not mark paid when the amount does not match the order total" do
    order = build_order(order_number: "ORD-WH-2")

    result = call_handler(payload_for(type: "checkout.session.completed", order: order, amount: 1000))

    expect(result.success?).to be(true)
    order.reload
    expect(order.payment_status).to eq("failed")
    expect(order.paid_amount).to be_nil
  end

  it "waits for async payment when completed but not yet paid" do
    order = build_order(order_number: "ORD-WH-3")

    result = call_handler(payload_for(type: "checkout.session.completed", order: order,
                                      payment_status: "unpaid"))

    expect(result.success?).to be(true)
    expect(order.reload.payment_status).to eq("unpaid")
  end

  it "marks failed on session expiry and clears the session id" do
    order = build_order(order_number: "ORD-WH-4")

    result = call_handler(payload_for(type: "checkout.session.expired", order: order,
                                      payment_status: "unpaid"))

    expect(result.success?).to be(true)
    order.reload
    expect(order.payment_status).to eq("failed")
    expect(order.stripe_checkout_session_id).to be_nil
  end

  it "is idempotent when the same completion is delivered twice" do
    order = build_order(order_number: "ORD-WH-5")
    payload = payload_for(type: "checkout.session.completed", order: order)

    call_handler(payload)
    paid_at = order.reload.paid_at
    result = call_handler(payload)

    expect(result.success?).to be(true)
    expect(order.reload.payment_status).to eq("paid")
    expect(order.paid_at).to eq(paid_at)
  end

  it "does not overwrite a paid order with a later failure event" do
    order = build_order(order_number: "ORD-WH-6")
    call_handler(payload_for(type: "checkout.session.completed", order: order))

    call_handler(payload_for(type: "checkout.session.expired", order: order,
                             payment_status: "unpaid"))

    expect(order.reload.payment_status).to eq("paid")
  end

  it "rejects an invalid signature" do
    order = build_order(order_number: "ORD-WH-7")
    payload = payload_for(type: "checkout.session.completed", order: order)

    result = call_handler(payload, signature: signature_for(payload, secret: "whsec_other"))

    expect(result.success?).to be(false)
    expect(order.reload.payment_status).to eq("unpaid")
  end

  it "rejects a stale signature timestamp" do
    order = build_order(order_number: "ORD-WH-8")
    payload = payload_for(type: "checkout.session.completed", order: order)

    result = call_handler(payload, signature: signature_for(payload, timestamp: 1.hour.ago.to_i))

    expect(result.success?).to be(false)
    expect(order.reload.payment_status).to eq("unpaid")
  end

  it "refuses when the webhook secret is not configured" do
    order = build_order(order_number: "ORD-WH-9")
    payload = payload_for(type: "checkout.session.completed", order: order)

    result = call_handler(payload, secret: nil)

    expect(result.success?).to be(false)
    expect(result.message).to include("STRIPE_WEBHOOK_SECRET")
    expect(order.reload.payment_status).to eq("unpaid")
  end

  it "finds the order by metadata order number after the session was cleared" do
    order = build_order(order_number: "ORD-WH-10", session_id: nil)

    result = call_handler(payload_for(type: "checkout.session.completed", order: order))

    expect(result.success?).to be(true)
    expect(order.reload.payment_status).to eq("paid")
  end

  it "ignores events for unknown orders" do
    order = build_order(order_number: "ORD-WH-11")
    payload = JSON.generate(
      type: "checkout.session.completed",
      data: { object: { id: "cs_unknown", payment_status: "paid", amount_total: 1100,
                        metadata: { order_number: "ORD-UNKNOWN" } } }
    )

    result = call_handler(payload)

    expect(result.success?).to be(true)
    expect(order.reload.payment_status).to eq("unpaid")
  end
end
