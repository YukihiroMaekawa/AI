# frozen_string_literal: true

require "rails_helper"

RSpec.describe Payments::CardCharge do
  def build_order(order_number: "ORD-CHG-1", status: "shipped", **attrs)
    variant = create_product(code: "CHG-#{order_number}", price: 1000, tax_rate: 10)
    order = create_order_with_line(order_number: order_number, product: variant,
                                   quantity: 1, status: status, **attrs)
    order.update!(stripe_customer_id: "cus_test", stripe_payment_method_id: "pm_test",
                  card_authorized_at: 1.day.ago)
    order
  end

  def enabled_client
    instance_double(Payments::StripeClient, enabled?: true)
  end

  it "charges the order total and creates the payment receipt on success" do
    order = build_order
    client = enabled_client
    allow(client).to receive(:create_payment_intent)
      .and_return("id" => "pi_charge_1", "status" => "succeeded", "amount_received" => 1100)

    result = described_class.call(order: order, client: client)

    expect(result.success?).to be(true)
    order.reload
    expect(order.payment_status).to eq("paid")
    expect(order.paid_amount).to eq(1100)
    receipt = order.order_payment
    expect(receipt.payment_method).to eq("credit_card")
    expect(receipt.amount).to eq(1100)
    expect(receipt.stripe_payment_intent_id).to eq("pi_charge_1")
    history = order.card_payment_histories.sole
    expect([ history.kind, history.status, history.amount ])
      .to eq([ "charge", "succeeded", 1100 ])
    expect(client).to have_received(:create_payment_intent).with(
      amount: 1100, customer_id: "cus_test", payment_method_id: "pm_test",
      order_number: order.order_number, purpose: "charge", off_session: true
    )
  end

  it "records the failure history without a receipt when the card is declined" do
    order = build_order
    client = enabled_client
    allow(client).to receive(:create_payment_intent)
      .and_raise(Payments::StripeClient::Error.new(
                   :card_declined, "カードが拒否されました", payment_intent_id: "pi_charge_ng"
                 ))

    result = described_class.call(order: order, client: client)

    expect(result.success?).to be(false)
    order.reload
    expect(order.payment_status).to eq("failed")
    expect(order.order_payment).to be_nil
    history = order.card_payment_histories.sole
    expect([ history.kind, history.status, history.amount ])
      .to eq([ "charge", "failed", 1100 ])
    expect(history.message).to include("拒否")
    # 失敗した注文はバッチ対象から外れる（再試行しない）
    expect(Order.card_charge_targets).not_to include(order)
  end

  it "does not mark paid when the charged amount differs from the order total" do
    order = build_order
    client = enabled_client
    allow(client).to receive(:create_payment_intent)
      .and_return("id" => "pi_charge_2", "status" => "succeeded", "amount_received" => 999)

    result = described_class.call(order: order, client: client)

    expect(result.success?).to be(false)
    order.reload
    expect(order.payment_status).to eq("failed")
    expect(order.order_payment).to be_nil
  end

  it "refuses orders that are not fully shipped" do
    order = build_order(status: "partially_shipped")
    client = enabled_client
    allow(client).to receive(:create_payment_intent)

    result = described_class.call(order: order, client: client)

    expect(result.success?).to be(false)
    expect(result.message).to include("全ての履行")
    expect(client).not_to have_received(:create_payment_intent)
    expect(order.card_payment_histories.count).to eq(0)
  end

  it "does not change the order when the key is not configured" do
    order = build_order
    client = instance_double(Payments::StripeClient, enabled?: false)

    result = described_class.call(order: order, client: client)

    expect(result.success?).to be(false)
    expect(order.reload.payment_status).to eq("unpaid")
    expect(order.card_payment_histories.count).to eq(0)
  end
end

RSpec.describe Payments::CardCharge, "unfinished intent" do
  it "records failure when the intent does not succeed" do
    variant = create_product(code: "CHGX-1", price: 1000, tax_rate: 10)
    order = create_order_with_line(order_number: "ORD-CHGX-1", product: variant,
                                   quantity: 1, status: "shipped")
    order.update!(stripe_customer_id: "cus_test", stripe_payment_method_id: "pm_test")
    client = instance_double(Payments::StripeClient, enabled?: true)
    allow(client).to receive(:create_payment_intent)
      .and_return("id" => "pi_action", "status" => "requires_action",
                  "amount_received" => 0,
                  "last_payment_error" => { "message" => "認証が必要です" })

    result = described_class.call(order: order, client: client)

    expect(result.success?).to be(false)
    expect(result.message).to eq("認証が必要です")
    expect(order.reload.payment_status).to eq("failed")
    expect(order.order_payment).to be_nil
  end
end

RSpec.describe Payments::CardCharge, "failure message fallback" do
  it "falls back to the intent status when Stripe gives no error message" do
    variant = create_product(code: "CHGY-1", price: 1000, tax_rate: 10)
    order = create_order_with_line(order_number: "ORD-CHGY-1", product: variant,
                                   quantity: 1, status: "shipped")
    order.update!(stripe_customer_id: "cus_test", stripe_payment_method_id: "pm_test")
    client = instance_double(Payments::StripeClient, enabled?: true)
    allow(client).to receive(:create_payment_intent)
      .and_return("id" => "pi_processing", "status" => "processing",
                  "amount_received" => 0)

    result = described_class.call(order: order, client: client)

    expect(result.success?).to be(false)
    expect(result.message).to include("processing")
  end
end
