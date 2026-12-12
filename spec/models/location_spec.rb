# frozen_string_literal: true

require "rails_helper"

RSpec.describe Location do
  it "code must be unique within a warehouse but can repeat across warehouses" do
    duplicate = Location.new(warehouse: warehouses(:main), code: "A001", name: "重複ロケ")
    expect(duplicate.valid?).to be_falsey
    expect(duplicate.errors[:code]).to be_present

    other = Location.new(warehouse: warehouses(:sub), code: "A001", name: "サブ側ロケ")
    expect(other.valid?).to be_truthy
  end

  it "priority defaults to 100 and must be a positive integer" do
    location = Location.create!(warehouse: warehouses(:main), code: "P001", name: "優先順位ロケ")
    expect(location.priority).to eq(100)

    [ 0, -1, 1.5, nil ].each do |invalid|
      location.priority = invalid
      expect(location.valid?).to be_falsey
      expect(location.errors[:priority]).to be_present
    end

    location.priority = 1
    expect(location.valid?).to be_truthy
  end
end
