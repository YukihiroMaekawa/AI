# frozen_string_literal: true

require "test_helper"

# 容積ルール（箱の容量と容積率）の定義そのものを固定する
class BoxCapacityTest < ActiveSupport::TestCase
  test "box capacity is 100" do
    assert_equal 100, BoxCapacity::CAPACITY
  end

  test "units per box is capacity divided by volume rate, floored" do
    assert_equal 5, BoxCapacity.units_per_box(20)
    assert_equal 1, BoxCapacity.units_per_box(100)
    assert_equal 3, BoxCapacity.units_per_box(33)
  end

  test "units per box is nil when volume rate is not set" do
    assert_nil BoxCapacity.units_per_box(nil)
  end

  test "per unit volume is the rate itself, or zero when not set" do
    assert_equal 20, BoxCapacity.per_unit(20)
    assert_equal 0, BoxCapacity.per_unit(nil)
  end
end
