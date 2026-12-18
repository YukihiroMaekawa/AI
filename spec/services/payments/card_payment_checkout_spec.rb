# frozen_string_literal: true

require "rails_helper"

# カード決済開始。金額は注文金額（クーポン・ポイント割引後の税込合計）と
# 一致させる（お金の処理のため、金額の組み合わせを固定する）。
RSpec.describe Payments::CardPaymentCheckout do
  def build_order(order_number:, price: 1000, quantity: 1, **attrs)
    variant = create_product(code: "PAY-#{order_number}", price: price, tax_rate: 10)
    create_order_with_line(order_number: order_number, product: variant,
                           quantity: quantity, **attrs)
  end

  def fake_client(session: { "id" => "cs_test_1", "url" => "https://checkout.example/cs_test_1" })
    client = instance_double(Payments::StripeClient, enabled?: true)
    allow(client).to receive(:create_checkout_session).and_return(session)
    client
  end

  def call_checkout(order, client)
    described_class.call(order: order, success_url: "https://example.com/ok",
                         cancel_url: "https://example.com/ng", client: client)
  end

  it "creates a session for the order total and records the session id" do
    order = build_order(order_number: "ORD-PAY-1")
    client = fake_client

    result = call_checkout(order, client)

    expect(result.success?).to be(true)
    expect(result.checkout_url).to eq("https://checkout.example/cs_test_1")
    expect(client).to have_received(:create_checkout_session)
      .with(amount: 1100, order_number: "ORD-PAY-1",
            success_url: "https://example.com/ok", cancel_url: "https://example.com/ng")
    expect(order.reload.stripe_checkout_session_id).to eq("cs_test_1")
    expect(order.payment_status).to eq("unpaid")
  end

  it "uses the total after point discount as the charge amount" do
    customers(:cus_one).update!(point_balance: 300)
    order = build_order(order_number: "ORD-PAY-2", used_points: 300)
    client = fake_client

    result = call_checkout(order, client)

    expect(result.success?).to be(true)
    expect(client).to have_received(:create_checkout_session)
      .with(hash_including(amount: 800))
  end

  it "refuses when the secret key is not configured" do
    order = build_order(order_number: "ORD-PAY-3")
    client = instance_double(Payments::StripeClient, enabled?: false)

    result = call_checkout(order, client)

    expect(result.success?).to be(false)
    expect(result.message).to include("STRIPE_SECRET_KEY が未設定")
    expect(order.reload.stripe_checkout_session_id).to be_nil
  end

  it "refuses non-credit-card orders without calling Stripe" do
    order = build_order(order_number: "ORD-PAY-4", payment_method: "bank_transfer")
    client = fake_client

    result = call_checkout(order, client)

    expect(result.success?).to be(false)
    expect(result.message).to include("クレジットカードの注文だけ")
    expect(client).not_to have_received(:create_checkout_session)
  end

  it "refuses already paid orders" do
    order = build_order(order_number: "ORD-PAY-5")
    order.update!(payment_status: :paid, paid_amount: 1100, paid_at: Time.current)
    client = fake_client

    result = call_checkout(order, client)

    expect(result.success?).to be(false)
    expect(result.message).to include("決済済み")
    expect(client).not_to have_received(:create_checkout_session)
  end

  it "refuses unpriced orders" do
    variant = create_product(code: "PAY-UNPRICED")
    order = create_order_with_line(order_number: "ORD-PAY-6", product: variant, quantity: 1)
    client = fake_client

    result = call_checkout(order, client)

    expect(result.success?).to be(false)
    expect(result.message).to include("金額が未確定")
    expect(client).not_to have_received(:create_checkout_session)
  end

  it "returns the Stripe error message on failure" do
    order = build_order(order_number: "ORD-PAY-7")
    client = instance_double(Payments::StripeClient, enabled?: true)
    allow(client).to receive(:create_checkout_session)
      .and_raise(Payments::StripeClient::Error.new(:api_error, "Stripe API でエラーが発生しました"))

    result = call_checkout(order, client)

    expect(result.success?).to be(false)
    expect(result.message).to include("Stripe API でエラー")
    expect(order.reload.stripe_checkout_session_id).to be_nil
  end
end
