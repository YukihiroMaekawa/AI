# frozen_string_literal: true

require "test_helper"

class ApiV1OrderSerializerTest < ActiveSupport::TestCase
  test "delivery_date is nil when the order has no delivery date" do
    order = Order.new(order_number: "API-SER-001", status: "pending",
                      recipient_name: "テスト", recipient_address: "東京都")

    json = Api::V1::OrderSerializer.new(order).as_json
    assert_nil json[:delivery_date]
    assert_equal [], json[:lines]
    assert_equal "yamato", json[:carrier]
  end
end
