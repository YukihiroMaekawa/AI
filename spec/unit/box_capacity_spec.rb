# frozen_string_literal: true

require_relative "unit_helper"

# 容積ルール（箱の容量と容積率）の定義そのものを固定する
RSpec.describe Shipping::BoxCapacity do
  it "box capacity is 100" do
    expect(Shipping::BoxCapacity::CAPACITY).to eq(100)
  end

  it "units per box is capacity divided by volume rate, floored" do
    expect(Shipping::BoxCapacity.units_per_box(20)).to eq(5)
    expect(Shipping::BoxCapacity.units_per_box(100)).to eq(1)
    expect(Shipping::BoxCapacity.units_per_box(33)).to eq(3)
  end

  it "units per box is nil when volume rate is not set" do
    expect(Shipping::BoxCapacity.units_per_box(nil)).to be_nil
  end

  it "per unit volume is the rate itself, or zero when not set" do
    expect(Shipping::BoxCapacity.per_unit(20)).to eq(20)
    expect(Shipping::BoxCapacity.per_unit(nil)).to eq(0)
  end
end
