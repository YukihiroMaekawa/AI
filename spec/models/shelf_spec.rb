# frozen_string_literal: true

require "rails_helper"

RSpec.describe Shelf do
  it "qr_payload contains warehouse, location and shelf codes" do
    expect(shelves(:a001_001).qr_payload).to eq("SHELF1:MAIN:A001:001")
    expect(shelves(:a002_001).qr_payload).to eq("SHELF1:MAIN:A002:001")
  end

  it "code must be unique within a location but can repeat across locations" do
    duplicate = Shelf.new(location: locations(:a001), code: "001")
    expect(duplicate.valid?).to be_falsey
    expect(duplicate.errors[:code]).to be_present

    other_location = Location.create!(warehouse: warehouses(:sub), code: "B001", name: "サブロケ")
    shelf = Shelf.new(location: other_location, code: "001", name: "棚")
    expect(shelf.valid?).to be_truthy
  end
end
