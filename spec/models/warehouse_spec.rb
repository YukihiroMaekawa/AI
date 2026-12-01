# frozen_string_literal: true

require "rails_helper"

RSpec.describe Warehouse do
  it "code must be unique across all warehouses" do
    duplicate = Warehouse.new(code: "MAIN", name: "重複倉庫")

    expect(duplicate.valid?).to be_falsey
    expect(duplicate.errors[:code]).to be_present
  end

  it "code and name are required" do
    warehouse = Warehouse.new(code: nil, name: nil)

    expect(warehouse.valid?).to be_falsey
    expect(warehouse.errors[:code]).to be_present
    expect(warehouse.errors[:name]).to be_present
  end
end
