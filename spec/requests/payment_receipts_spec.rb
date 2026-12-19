# frozen_string_literal: true

require "rails_helper"

RSpec.describe "Payment receipts" do
  it "lists receipts with labels, order links and filters" do
    product = create_product(code: "PAYMENT-LIST", price: 1000, tax_rate: 10)
    order = create_order_with_line(
      order_number: "PAYMENT-LIST-ORDER", product: product, quantity: 1,
      payment_method: "bank_transfer"
    )
    receipt = PaymentReceipt.create!(
      unique_key: "payment-list-receipt", order_number: order.order_number,
      amount: 1100, payment_method: "bank_transfer",
      received_at: Time.zone.parse("2026-12-01 10:00"),
      match_status: "matched"
    )
    PaymentReceipt.create!(
      unique_key: "payment-list-other", order_number: "MISSING-ORDER",
      amount: 500, payment_method: "cash_on_delivery",
      received_at: Time.zone.parse("2026-12-02 10:00"),
      match_status: "unmatched", match_reason: "order_not_found"
    )

    get payment_receipts_path

    expect(response).to have_http_status(:success)
    expect(response.body).to include('"component":"payment_receipts/index"')
    expect(inertia_props.fetch("receipts")).to include(
      include(
        "id" => receipt.id,
        "unique_key" => "payment-list-receipt",
        "order_number" => order.order_number,
        "order_url" => edit_order_path(order),
        "amount_label" => "¥1,100",
        "payment_method_label" => "銀行振込",
        "match_status_label" => "照合済み"
      )
    )
    expect(inertia_props.fetch("payment_methods").map { |option| option["value"] })
      .to eq(PaymentReceipt::PAYMENT_METHODS.keys)
    expect(inertia_props.fetch("match_statuses").map { |option| option["value"] })
      .to eq(PaymentReceipt::MATCH_STATUSES.keys)

    get payment_receipts_path, params: {
      payment_method: "cash_on_delivery", date_from: "2026-12-02",
      date_to: "2026-12-02", match_status: "unmatched"
    }

    expect(inertia_props.fetch("receipts").map { |item| item["unique_key"] })
      .to eq([ "payment-list-other" ])
    expect(inertia_props.fetch("receipts").first["match_reason_label"]).to eq("注文がありません")
  end

  it "requires the payment_receipts screen permission", :unauthenticated do
    sign_in_as(create_user_with_screens(%w[batch_runs]))

    get payment_receipts_path

    expect(response).to have_http_status(:forbidden)
  end

  it "allows a user with only read permission on the screen", :unauthenticated do
    sign_in_as(create_user_with_screens(%w[payment_receipts], operations: %w[read]))

    get payment_receipts_path

    expect(response).to have_http_status(:success)
  end
end
