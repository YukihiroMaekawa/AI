# frozen_string_literal: true

require "test_helper"

# 伝票番号の採番ルール（本体番号と枝番）の定義そのものを固定する
class SlipNumberTest < ActiveSupport::TestCase
  test "order slip number is DSP-date plus zero-padded order id" do
    order = orders(:ord_001)
    expected = "DSP-20261201-#{format('%06d', order.id % 1_000_000)}"
    assert_equal expected, SlipNumber.for_order(order, on: Date.new(2026, 12, 1))
  end

  test "box slip number appends a two-digit sequence to the order slip number" do
    order = orders(:ord_001)
    order.slip_number = "DSP-20261201-000001"

    assert_equal "DSP-20261201-000001-01", SlipNumber.for_box(order, 1)
    assert_equal "DSP-20261201-000001-12", SlipNumber.for_box(order, 12)
  end
end
