# frozen_string_literal: true

require "rails_helper"

RSpec.describe TruckTracking::Distance do
  it "sums straight-line distances between chronological position samples" do
    locations = [
      { latitude: 0.0, longitude: 0.0 },
      { latitude: 0.0, longitude: 1.0 },
      { latitude: 1.0, longitude: 1.0 }
    ]

    expect(described_class.call(locations: locations)).to eq(222.39)
  end

  it "returns zero when there is fewer than two samples" do
    expect(described_class.call(locations: [])).to eq(0)
    expect(described_class.call(locations: [ { latitude: 0.0, longitude: 0.0 } ])).to eq(0)
  end
end
