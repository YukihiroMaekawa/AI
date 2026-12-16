# frozen_string_literal: true

require "rails_helper"

RSpec.describe InboundScheduleLine do
  def build_line(overrides = {})
    InboundScheduleLine.new({
      inbound_schedule: inbound_schedules(:inb_002),
      product_variant: product_variants(:two), quantity: 3
    }.merge(overrides))
  end

  it "is valid without shelf and received_at (before receipt is confirmed)" do
    expect(build_line).to be_valid
  end

  it "quantity must be a positive integer" do
    expect(build_line(quantity: 0)).not_to be_valid
    expect(build_line(quantity: -1)).not_to be_valid
    expect(build_line(quantity: nil)).not_to be_valid
    expect(build_line(quantity: 1.5)).not_to be_valid
  end

  it "SKU must be unique within a schedule" do
    # inb_002 には product_variants(:one) の明細が既にある
    expect(build_line(product_variant: product_variants(:one))).not_to be_valid
  end
end
