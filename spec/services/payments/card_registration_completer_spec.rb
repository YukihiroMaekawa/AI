# frozen_string_literal: true

require "rails_helper"

RSpec.describe Payments::CardRegistrationCompleter do
  def build_order(order_number: "ORD-COMP-1")
    variant = create_product(code: "COMP-#{order_number}", price: 1000, tax_rate: 10)
    order = create_order_with_line(order_number: order_number, product: variant, quantity: 1)
    order.update!(stripe_setup_session_id: "cs_setup_1")
    order
  end

  def setup_session(status: "succeeded")
    {
      "id" => "cs_setup_1", "mode" => "setup", "customer" => "cus_test",
      "setup_intent" => { "id" => "seti_1", "status" => status,
                          "payment_method" => "pm_test", "customer" => "cus_test" }
    }
  end

  def enabled_client
    instance_double(Payments::StripeClient, enabled?: true)
  end

  it "saves the card, authorizes 1 yen, cancels it, and records both histories" do
    order = build_order
    client = enabled_client
    allow(client).to receive(:retrieve_checkout_session).and_return(setup_session)
    allow(client).to receive(:create_payment_intent)
      .and_return("id" => "pi_auth_1", "status" => "requires_capture")
    allow(client).to receive(:cancel_payment_intent)
      .and_return("id" => "pi_auth_1", "status" => "canceled")

    result = described_class.call(order: order, session_id: "cs_setup_1", client: client)

    expect(result.success?).to be(true)
    expect(result.message).to be_nil
    order.reload
    expect(order.stripe_customer_id).to eq("cus_test")
    expect(order.stripe_payment_method_id).to eq("pm_test")
    expect(order.stripe_setup_session_id).to be_nil
    expect(order.card_authorized_at).to be_present
    expect(order.card_payment_status_label).to eq("与信済み")

    histories = order.card_payment_histories.order(:id)
    expect(histories.map { |h| [ h.kind, h.status, h.amount ] }).to eq([
      [ "authorization", "succeeded", 1 ],
      [ "authorization_cancellation", "succeeded", 1 ]
    ])
    expect(client).to have_received(:create_payment_intent).with(
      amount: 1, customer_id: "cus_test", payment_method_id: "pm_test",
      order_number: order.order_number, purpose: "authorization",
      capture_method: "manual", off_session: true
    )
    expect(client).to have_received(:cancel_payment_intent).with("pi_auth_1")
    # 入金データは決済成功まで作らない
    expect(order.order_payment).to be_nil
  end

  it "is idempotent when called again after completion" do
    order = build_order
    order.update!(stripe_customer_id: "cus_test", stripe_payment_method_id: "pm_test",
                  stripe_setup_session_id: nil, card_authorized_at: Time.current)
    client = enabled_client
    allow(client).to receive(:retrieve_checkout_session)

    result = described_class.call(order: order, session_id: "cs_setup_1", client: client)

    expect(result.success?).to be(true)
    expect(client).not_to have_received(:retrieve_checkout_session)
    expect(order.card_payment_histories.count).to eq(0)
  end

  it "records a failed authorization history but keeps the saved card" do
    order = build_order
    client = enabled_client
    allow(client).to receive(:retrieve_checkout_session).and_return(setup_session)
    allow(client).to receive(:create_payment_intent)
      .and_raise(Payments::StripeClient::Error.new(
                   :card_declined, "カードが拒否されました", payment_intent_id: "pi_auth_ng"
                 ))

    result = described_class.call(order: order, session_id: "cs_setup_1", client: client)

    expect(result.success?).to be(true)
    expect(result.message).to include("1円与信に失敗")
    order.reload
    expect(order.card_registered?).to be(true)
    expect(order.card_authorized_at).to be_nil
    history = order.card_payment_histories.sole
    expect(history.kind).to eq("authorization")
    expect(history.status).to eq("failed")
    expect(history.stripe_payment_intent_id).to eq("pi_auth_ng")
  end

  it "records a failed cancellation history" do
    order = build_order
    client = enabled_client
    allow(client).to receive(:retrieve_checkout_session).and_return(setup_session)
    allow(client).to receive(:create_payment_intent)
      .and_return("id" => "pi_auth_1", "status" => "requires_capture")
    allow(client).to receive(:cancel_payment_intent)
      .and_raise(Payments::StripeClient::Error.new(:api_error, "取り消しエラー"))

    result = described_class.call(order: order, session_id: "cs_setup_1", client: client)

    expect(result.success?).to be(true)
    expect(result.message).to include("取り消しに失敗")
    histories = order.card_payment_histories.order(:id)
    expect(histories.map { |h| [ h.kind, h.status ] }).to eq([
      [ "authorization", "succeeded" ],
      [ "authorization_cancellation", "failed" ]
    ])
  end

  it "fails when the setup intent has not succeeded" do
    order = build_order
    client = enabled_client
    allow(client).to receive(:retrieve_checkout_session)
      .and_return(setup_session(status: "requires_payment_method"))

    result = described_class.call(order: order, session_id: "cs_setup_1", client: client)

    expect(result.success?).to be(false)
    expect(order.reload.card_registered?).to be(false)
    expect(order.card_payment_histories.count).to eq(0)
  end

  it "refuses when the key is not configured" do
    order = build_order
    client = instance_double(Payments::StripeClient, enabled?: false)

    result = described_class.call(order: order, session_id: "cs_setup_1", client: client)

    expect(result.success?).to be(false)
    expect(result.message).to include("STRIPE_SECRET_KEY")
  end
end

RSpec.describe Payments::CardRegistrationCompleter, "session variants" do
  def build_order(order_number)
    variant = create_product(code: "COMPX-#{order_number}", price: 1000, tax_rate: 10)
    create_order_with_line(order_number: order_number, product: variant, quantity: 1)
  end

  def enabled_client
    instance_double(Payments::StripeClient, enabled?: true)
  end

  it "fails when the session is not setup mode or lacks a payment method" do
    order = build_order("ORD-COMPX-1")
    client = enabled_client
    allow(client).to receive(:retrieve_checkout_session)
      .and_return("mode" => "payment", "setup_intent" => { "status" => "succeeded" })
    expect(described_class.call(order: order, session_id: "cs_1", client: client).success?)
      .to be(false)

    allow(client).to receive(:retrieve_checkout_session)
      .and_return("mode" => "setup", "customer" => "cus_test",
                  "setup_intent" => { "status" => "succeeded", "payment_method" => nil })
    expect(described_class.call(order: order, session_id: "cs_1", client: client).success?)
      .to be(false)
    expect(order.reload.card_registered?).to be(false)
  end

  it "falls back to the setup intent customer when the session has none" do
    order = build_order("ORD-COMPX-2")
    client = enabled_client
    allow(client).to receive(:retrieve_checkout_session)
      .and_return("mode" => "setup", "customer" => nil,
                  "setup_intent" => { "status" => "succeeded",
                                      "payment_method" => "pm_test",
                                      "customer" => "cus_from_intent" })
    allow(client).to receive(:create_payment_intent)
      .and_return("id" => "pi_auth_9", "status" => "requires_capture")
    allow(client).to receive(:cancel_payment_intent)
      .and_return("id" => "pi_auth_9", "status" => "canceled")

    result = described_class.call(order: order, session_id: "cs_1", client: client)

    expect(result.success?).to be(true)
    expect(order.reload.stripe_customer_id).to eq("cus_from_intent")
  end

  it "returns the Stripe error when retrieving the session fails" do
    order = build_order("ORD-COMPX-3")
    client = enabled_client
    allow(client).to receive(:retrieve_checkout_session)
      .and_raise(Payments::StripeClient::Error.new(:api_error, "取得エラー"))

    result = described_class.call(order: order, session_id: "cs_1", client: client)

    expect(result.success?).to be(false)
    expect(result.message).to eq("取得エラー")
  end
end
