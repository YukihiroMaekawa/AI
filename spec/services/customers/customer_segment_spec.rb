# frozen_string_literal: true

require "rails_helper"

RSpec.describe Customers::CustomerSegment do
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

  it "filters by customers having points expiring within 30 days" do
    expiring = Customer.create!(code: "CUS-EXP", name: "失効間近",
                                email: "exp@example.com", point_balance: 50)
    expiring.point_lots.create!(source_kind: "earned", granted_points: 50,
                                remaining_points: 50,
                                expires_on: Date.current + 30)
    later = Customer.create!(code: "CUS-LATER", name: "まだ先",
                             email: "later@example.com", point_balance: 50)
    later.point_lots.create!(source_kind: "earned", granted_points: 50,
                             remaining_points: 50,
                             expires_on: Date.current + 31)
    used = Customer.create!(code: "CUS-USED", name: "使用済み",
                            email: "used@example.com", point_balance: 0)
    used.point_lots.create!(source_kind: "earned", granted_points: 50,
                            remaining_points: 0,
                            expires_on: Date.current + 10)

    segment = described_class.new(has_expiring_points: "true")
    expect(codes(segment)).to eq(%w[CUS-EXP])
    expect(segment.stored_conditions).to eq({ has_expiring_points: true })
    expect(segment.candidates_with_total(limit: 10)[:total]).to eq(1)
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

  it "filters by minimum customer rank" do
    rich = Customer.create!(code: "CUS-010", name: "上位顧客", email: "rich@example.com")
    order = Order.new(payment_method: "credit_card", customer: rich, order_number: "ORD-RANK-1",
                      recipient_name: "上位太郎", recipient_address: "東京都千代田区1-1-1",
                      delivery_date: Date.new(2026, 12, 20), status: "shipped")
    order.order_lines.build(product_variant: product_variants(:one), quantity: 1,
                            unit_price: 100_000, tax_rate: 10)
    order.save!

    expect(codes(described_class.new(min_rank: "2"))).to eq(%w[CUS-010])
    expect(codes(described_class.new(min_rank: "1"))).to eq(%w[CUS-001 CUS-002 CUS-010])
    expect(described_class.new(min_rank: "2").stored_conditions).to eq({ min_rank: 2 })
  end

  it "ignores blank and invalid condition values" do
    segment = described_class.new(min_point_balance: "", min_orders_count: "abc",
                                  min_rank: "9", last_order_before_days: "-1")
    expect(codes(segment)).to eq(%w[CUS-001 CUS-002])
    expect(segment.stored_conditions).to eq({})
  end

  it "combines conditions with AND" do
    segment = described_class.new(min_point_balance: "50", min_orders_count: "2")
    expect(codes(segment)).to eq(%w[CUS-001])
  end

  it "candidates_with_total caps candidates at the limit and reports the total" do
    (3..7).each do |i|
      Customer.create!(code: format("CUS-%03d", i), name: "顧客#{i}",
                       email: "customer#{i}@example.com")
    end

    result = described_class.new.candidates_with_total(limit: 3)
    expect(result[:candidates].map(&:code)).to eq(%w[CUS-001 CUS-002 CUS-003])
    expect(result[:total]).to eq(7)
  end

  it "candidates_with_total applies conditions to both candidates and total" do
    result = described_class.new(min_point_balance: "91").candidates_with_total(limit: 10)
    expect(result[:candidates].map(&:code)).to eq(%w[CUS-001])
    expect(result[:total]).to eq(1)
  end

  it "candidates_with_total caps rank-filtered candidates and reports the total" do
    result = described_class.new(min_rank: "1").candidates_with_total(limit: 1)
    expect(result[:candidates].map(&:code)).to eq(%w[CUS-001])
    expect(result[:total]).to eq(2)
  end
end
