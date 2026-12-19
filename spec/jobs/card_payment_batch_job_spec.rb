# frozen_string_literal: true

require "rails_helper"

RSpec.describe CardPaymentBatchJob do
  def shipped_card_order(order_number)
    variant = create_product(code: "JOB-#{order_number}", price: 1000, tax_rate: 10)
    order = create_order_with_line(order_number: order_number, product: variant,
                                   quantity: 1, status: "shipped")
    order.update!(stripe_customer_id: "cus_test", stripe_payment_method_id: "pm_test")
    order
  end

  def batch
    BatchRun.create!(kind: "card_payment_charge", total_count: 2, input: { trigger: "auto" })
  end

  it "charges every target and records per-order results on the batch" do
    ok_order = shipped_card_order("ORD-JOB-1")
    ng_order = shipped_card_order("ORD-JOB-2")
    charger = class_double(Payments::CardCharge)
    allow(charger).to receive(:call) do |order:|
      if order == ok_order
        Payments::CardCharge::Result.new(success: true, message: nil)
      else
        Payments::CardCharge::Result.new(success: false, message: "カードが拒否されました")
      end
    end
    allow(described_class).to receive(:charger_class).and_return(charger)

    run = batch
    described_class.perform_now(run.id)

    run.reload
    expect(run.status).to eq("completed")
    expect(run.success_count).to eq(1)
    expect(run.failure_count).to eq(1)
    expect(run.details).to eq([
      { "label" => ok_order.order_number, "ok" => true, "reason" => nil },
      { "label" => ng_order.order_number, "ok" => false, "reason" => "カードが拒否されました" }
    ])
  end

  it "does not run twice for the same batch" do
    shipped_card_order("ORD-JOB-3")
    charger = class_double(Payments::CardCharge)
    allow(charger).to receive(:call)
      .and_return(Payments::CardCharge::Result.new(success: true, message: nil))
    allow(described_class).to receive(:charger_class).and_return(charger)

    run = batch
    described_class.perform_now(run.id)
    described_class.perform_now(run.id)

    expect(charger).to have_received(:call).once
  end
end

RSpec.describe CardPaymentScheduleJob do
  def shipped_card_order(order_number)
    variant = create_product(code: "SCH-#{order_number}", price: 1000, tax_rate: 10)
    order = create_order_with_line(order_number: order_number, product: variant,
                                   quantity: 1, status: "shipped")
    order.update!(stripe_customer_id: "cus_test", stripe_payment_method_id: "pm_test")
    order
  end

  it "starts a batch when targets exist and the key is configured" do
    shipped_card_order("ORD-SCH-1")
    allow(Payments::StripeClient).to receive(:enabled?).and_return(true)
    allow(BatchStarter).to receive(:call)

    described_class.perform_now

    expect(BatchStarter).to have_received(:call).with(
      kind: "card_payment_charge", job: CardPaymentBatchJob,
      total_count: 1, input: { trigger: "auto" }
    )
  end

  it "does nothing without targets or without the key" do
    allow(BatchStarter).to receive(:call)
    allow(Payments::StripeClient).to receive(:enabled?).and_return(true)
    described_class.perform_now
    expect(BatchStarter).not_to have_received(:call)

    shipped_card_order("ORD-SCH-2")
    allow(Payments::StripeClient).to receive(:enabled?).and_return(false)
    described_class.perform_now
    expect(BatchStarter).not_to have_received(:call)
  end
end
