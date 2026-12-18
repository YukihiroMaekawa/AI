# frozen_string_literal: true

require "rails_helper"

RSpec.describe Api::V1::OrderSerializer do
  it "delivery_date is nil when the order has no delivery date" do
    order = Order.new(payment_method: "credit_card", order_number: "API-SER-001", status: "pending",
                      recipient_name: "テスト", recipient_address: "東京都")

    json = Api::V1::OrderSerializer.new(order).as_json
    expect(json[:delivery_date]).to be_nil
    expect(json[:lines]).to eq([])
    expect(json[:carrier]).to eq("yamato")
  end
end
