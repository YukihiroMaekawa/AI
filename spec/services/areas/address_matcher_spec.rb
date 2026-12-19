# frozen_string_literal: true

require "rails_helper"

RSpec.describe Areas::AddressMatcher do
  it "prefers municipality-specific areas over prefecture-wide areas" do
    municipality_area = Area.create!(
      name: "東京東部",
      area_components_attributes: [ { prefecture: "東京都", municipality: "足立区" } ]
    )
    prefecture_area = Area.create!(
      name: "東京都全域",
      area_components_attributes: [ { prefecture: "東京都" } ]
    )

    result = described_class.call(address: "東京都 足立区千住1-1-1")

    expect(result).to eq([ municipality_area ])
    expect(result).not_to include(prefecture_area)
  end

  it "matches prefecture-level areas and returns no match for an unknown address" do
    area = Area.create!(
      name: "埼玉県",
      area_components_attributes: [ { prefecture: "埼玉県" } ]
    )

    expect(described_class.call(address: "埼玉県さいたま市")).to eq([ area ])
    expect(described_class.call(address: "北海道札幌市")).to eq([])
  end
end
