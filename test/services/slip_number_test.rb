# frozen_string_literal: true

require "test_helper"

# 伝票番号の採番ルール（箱割り時に箱ごとに採番）の定義そのものを固定する
class SlipNumberTest < ActiveSupport::TestCase
  test "box slip number is DSP packing date plus order id and two-digit sequence" do
    order = orders(:ord_001)
    base = "DSP-20261201-#{format('%06d', order.id % 1_000_000)}"

    assert_equal "#{base}-01", SlipNumber.for_box(order, 1, on: Date.new(2026, 12, 1))
    assert_equal "#{base}-12", SlipNumber.for_box(order, 12, on: Date.new(2026, 12, 1))
  end

  test "box slip number defaults to today as the packing date" do
    order = orders(:ord_001)
    expected = "DSP-#{Time.zone.today.strftime('%Y%m%d')}-#{format('%06d', order.id % 1_000_000)}-01"

    assert_equal expected, SlipNumber.for_box(order, 1)
  end
end
