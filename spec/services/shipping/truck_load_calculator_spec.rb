# frozen_string_literal: true

require "rails_helper"

RSpec.describe Shipping::TruckLoadCalculator do
  it "fills a truck with a combination of large and small packaging sizes" do
    expect(described_class.call(capacity: 380, packaging_sizes: [ 80, 100, 200 ]))
      .to eq(200 => 1, 100 => 1, 80 => 1)
  end

  it "chooses the combination that uses the most capacity before preferring larger sizes" do
    expect(described_class.call(capacity: 260, packaging_sizes: [ 80, 100, 200 ]))
      .to eq(200 => 0, 100 => 1, 80 => 2)
  end

  it "floors fractional capacity and returns zero counts below the smallest size" do
    expect(described_class.call(capacity: 379.99, packaging_sizes: [ 80, 100, 200 ]))
      .to eq(200 => 1, 100 => 0, 80 => 2)
    expect(described_class.call(capacity: 79.99, packaging_sizes: [ 80, 100, 200 ]))
      .to eq(200 => 0, 100 => 0, 80 => 0)
  end

  it "calculates large truck capacities without scaling work with capacity" do
    expect(described_class.call(capacity: 100_000_000, packaging_sizes: [ 80, 100, 200 ]))
      .to eq(200 => 500_000, 100 => 0, 80 => 0)
  end

  it "exposes capacity calculations from the truck master" do
    truck = Truck.new(capacity: 380)

    expect(truck.maximum_boxes_by_packaging_size).to eq(200 => 1, 100 => 1, 80 => 1)
    expect(truck.maximum_box_count).to eq(3)
  end
end
