# frozen_string_literal: true

require "rails_helper"

RSpec.describe Area do
  it "requires a name and at least one address component" do
    area = described_class.new(name: "東京都")

    expect(area).not_to be_valid
    expect(area.errors[:area_components]).to be_present
  end

  it "normalizes and validates a prefecture and optional municipality" do
    area = described_class.new(
      name: "東京東部",
      area_components_attributes: [
        { prefecture: " 東京都 ", municipality: " 足立区 " }
      ]
    )

    expect(area).to be_valid
    expect(area.area_components.first).to have_attributes(prefecture: "東京都", municipality: "足立区")
  end
end
