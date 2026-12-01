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
end
