# frozen_string_literal: true

require "rails_helper"
require "openssl"

# Stripe Webhook 受信。署名検証と、カード登録完了の委譲・金額一致時のみ
# 決済済みにする反映ルールを固定する（お金の処理のため金額の
# 組み合わせを含む）。
RSpec.describe Payments::StripeWebhookHandler do
  SECRET = "whsec_test_dummy"

  def build_order(order_number:, session_id: "cs_setup_1", **attrs)
    variant = create_product(code: "WH-#{order_number}", price: 1000, tax_rate: 10)
    order = create_order_with_line(order_number: order_number, product: variant,
                                   quantity: 1, **attrs)
    order.update!(stripe_setup_session_id: session_id) if session_id
    order
  end

  def signature_for(payload, secret: SECRET, timestamp: Time.current.to_i)
    digest = OpenSSL::HMAC.hexdigest("SHA256", secret, "#{timestamp}.#{payload}")
    "t=#{timestamp},v1=#{digest}"
  end

  def call_handler(payload, signature: signature_for(payload), secret: SECRET,
                   completer_class: Payments::CardRegistrationCompleter)
    described_class.call(payload: payload, signature: signature, secret: secret,
                         completer_class: completer_class)
  end

  def setup_completed_payload(order, session_id: "cs_setup_1")
    JSON.generate(
      type: "checkout.session.completed",
      data: { object: { id: session_id, mode: "setup",
                        metadata: { order_number: order.order_number } } }
    )
  end

  def charge_payload(type:, order:, amount: 1100, intent_id: "pi_charge_1",
                     purpose: "charge")
    JSON.generate(
      type: type,
      data: { object: {
        id: intent_id, amount: amount, amount_received: amount,
        metadata: { order_number: order.order_number, purpose: purpose },
        last_payment_error: { message: "カードが拒否されました" }
      } }
    )
  end

  it "delegates setup completion to the completer" do
    order = build_order(order_number: "ORD-WH-1")
    completer = class_double(Payments::CardRegistrationCompleter)
    allow(completer).to receive(:call)

    result = call_handler(setup_completed_payload(order), completer_class: completer)

    expect(result.success?).to be(true)
    expect(completer).to have_received(:call)
      .with(order: order, session_id: "cs_setup_1")
  end

  it "ignores non-setup checkout completion" do
    order = build_order(order_number: "ORD-WH-2")
    completer = class_double(Payments::CardRegistrationCompleter)
    allow(completer).to receive(:call)
    payload = JSON.generate(
      type: "checkout.session.completed",
      data: { object: { id: "cs_setup_1", mode: "payment",
                        metadata: { order_number: order.order_number } } }
    )

    result = call_handler(payload, completer_class: completer)

    expect(result.success?).to be(true)
    expect(completer).not_to have_received(:call)
  end

  it "marks paid and creates the receipt on charge success with a matching amount" do
    order = build_order(order_number: "ORD-WH-3", session_id: nil, status: "shipped")

    result = call_handler(charge_payload(type: "payment_intent.succeeded", order: order))

    expect(result.success?).to be(true)
    order.reload
    expect(order.payment_status).to eq("paid")
    expect(order.order_payment.amount).to eq(1100)
    history = order.card_payment_histories.sole
    expect([ history.kind, history.status ]).to eq([ "charge", "succeeded" ])
  end

  it "does not mark paid when the amount does not match the order total" do
    order = build_order(order_number: "ORD-WH-4", session_id: nil, status: "shipped")

    result = call_handler(charge_payload(type: "payment_intent.succeeded",
                                         order: order, amount: 1000))

    expect(result.success?).to be(true)
    order.reload
    expect(order.payment_status).to eq("unpaid")
    expect(order.order_payment).to be_nil
    expect(order.card_payment_histories.count).to eq(0)
  end

  it "ignores authorization payment intents" do
    order = build_order(order_number: "ORD-WH-5", session_id: nil)

    result = call_handler(charge_payload(type: "payment_intent.succeeded", order: order,
                                         amount: 1, purpose: "authorization"))

    expect(result.success?).to be(true)
    expect(order.reload.payment_status).to eq("unpaid")
    expect(order.card_payment_histories.count).to eq(0)
  end

  it "records the failure history without a receipt on charge failure" do
    order = build_order(order_number: "ORD-WH-6", session_id: nil, status: "shipped")

    result = call_handler(charge_payload(type: "payment_intent.payment_failed", order: order))

    expect(result.success?).to be(true)
    order.reload
    expect(order.payment_status).to eq("failed")
    expect(order.order_payment).to be_nil
    history = order.card_payment_histories.sole
    expect([ history.kind, history.status, history.amount ]).to eq([ "charge", "failed", 1100 ])
  end

  it "is idempotent when the same charge success is delivered twice" do
    order = build_order(order_number: "ORD-WH-7", session_id: nil, status: "shipped")
    payload = charge_payload(type: "payment_intent.succeeded", order: order)

    call_handler(payload)
    result = call_handler(payload)

    expect(result.success?).to be(true)
    expect(order.reload.payment_status).to eq("paid")
    expect(OrderPayment.where(order: order).count).to eq(1)
    expect(order.card_payment_histories.count).to eq(1)
  end

  it "is idempotent when the same charge failure is delivered twice" do
    order = build_order(order_number: "ORD-WH-12", session_id: nil, status: "shipped")
    payload = charge_payload(type: "payment_intent.payment_failed", order: order)

    call_handler(payload)
    result = call_handler(payload)

    expect(result.success?).to be(true)
    expect(order.card_payment_histories.count).to eq(1)
  end

  it "rejects an invalid signature" do
    order = build_order(order_number: "ORD-WH-8", session_id: nil, status: "shipped")
    payload = charge_payload(type: "payment_intent.succeeded", order: order)

    result = call_handler(payload, signature: signature_for(payload, secret: "whsec_other"))

    expect(result.success?).to be(false)
    expect(order.reload.payment_status).to eq("unpaid")
  end

  it "rejects a stale signature timestamp" do
    order = build_order(order_number: "ORD-WH-9", session_id: nil, status: "shipped")
    payload = charge_payload(type: "payment_intent.succeeded", order: order)

    result = call_handler(payload, signature: signature_for(payload, timestamp: 1.hour.ago.to_i))

    expect(result.success?).to be(false)
    expect(order.reload.payment_status).to eq("unpaid")
  end

  it "refuses when the webhook secret is not configured" do
    order = build_order(order_number: "ORD-WH-10", session_id: nil, status: "shipped")
    payload = charge_payload(type: "payment_intent.succeeded", order: order)

    result = call_handler(payload, secret: nil)

    expect(result.success?).to be(false)
    expect(result.message).to include("STRIPE_WEBHOOK_SECRET")
    expect(order.reload.payment_status).to eq("unpaid")
  end

  it "ignores unknown event types" do
    payload = JSON.generate(type: "customer.created", data: { object: { id: "cus_1" } })

    result = call_handler(payload)

    expect(result.success?).to be(true)
  end

  it "ignores events for unknown orders" do
    order = build_order(order_number: "ORD-WH-11", session_id: nil)
    payload = JSON.generate(
      type: "payment_intent.succeeded",
      data: { object: { id: "pi_unknown", amount_received: 1100,
                        metadata: { order_number: "ORD-UNKNOWN", purpose: "charge" } } }
    )

    result = call_handler(payload)

    expect(result.success?).to be(true)
    expect(order.reload.payment_status).to eq("unpaid")
  end
end
