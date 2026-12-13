# frozen_string_literal: true

require "rails_helper"

RSpec.describe CustomerSegment do
  def codes(segment)
    segment.candidates.map(&:code)
  end

  it "returns all customers with order aggregates when no conditions are given" do
    candidates = described_class.new.candidates
    expect(candidates.map(&:code)).to eq(%w[CUS-001 CUS-002])
    expect(candidates.map { |c| c.orders_count.to_i }).to eq([ 2, 1 ])
  end

  it "filters by minimum point balance" do
    expect(codes(described_class.new(min_point_balance: "91"))).to eq(%w[CUS-001])
    expect(codes(described_class.new(min_point_balance: "92"))).to be_empty
  end

  it "filters by minimum orders count" do
    expect(codes(described_class.new(min_orders_count: "2"))).to eq(%w[CUS-001])
  end

  it "filters by days since last order, optionally including never-ordered" do
    orders(:ord_001).update_columns(created_at: 100.days.ago)
    orders(:ord_002).update_columns(created_at: 90.days.ago)
    orders(:ord_003).update_columns(created_at: 1.day.ago)
    never = Customer.create!(code: "CUS-003", name: "未注文顧客", email: "never@example.com")

    expect(codes(described_class.new(last_order_before_days: "30"))).to eq(%w[CUS-001])
    expect(codes(described_class.new(last_order_before_days: "30",
                                     include_never_ordered: "true")))
      .to eq(%w[CUS-001 CUS-003])
    expect(never).to be_present
  end

  it "ignores blank and invalid condition values" do
    segment = described_class.new(min_point_balance: "", min_orders_count: "abc",
                                  last_order_before_days: "-1")
    expect(codes(segment)).to eq(%w[CUS-001 CUS-002])
    expect(segment.stored_conditions).to eq({})
  end

  it "combines conditions with AND" do
    segment = described_class.new(min_point_balance: "50", min_orders_count: "2")
    expect(codes(segment)).to eq(%w[CUS-001])
  end
end
