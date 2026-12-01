# frozen_string_literal: true

require "rails_helper"

RSpec.describe Allocation do
  def allocated_order(quantity: 25)
    create_allocated_order(
      order_number: "ORD-MDL-001", product: products(:one), quantity: quantity,
      recipient_name: "テスト", recipient_address: "東京都",
      delivery_date: Date.new(2026, 12, 20), status: "pending"
    )
  end

  it "ordered sorts by location code then shelf code and preloads stock" do
    order = allocated_order
    ordered = order.allocations.ordered.to_a
    expect(ordered.size).to eq(2)
    keys = ordered.map { |a| [ a.stock.shelf.location.code, a.stock.shelf.code ] }
    expect(keys).to eq(keys.sort)
    expect(ordered.first.association(:stock).loaded?).to be_truthy
  end

  it "the same stock cannot be allocated twice to one order line" do
    order = allocated_order
    line = order.order_lines.first
    stock = order.allocations.first.stock

    duplicate = Allocation.new(order_line: line, stock: stock, quantity: 1)

    expect(duplicate.valid?).to be_falsey
    expect(duplicate.errors[:stock_id]).to be_present
  end

  it "inspected? reflects whether inspected_at is set" do
    allocation = allocated_order.allocations.first
    expect(allocation.inspected?).to be_falsey

    allocation.update!(inspected_at: Time.current)
    expect(allocation.reload.inspected?).to be_truthy
  end

  it "quantity must be positive" do
    order = allocated_order
    line = order.order_lines.first

    allocation = Allocation.new(order_line: line, stock: stocks(:b_001), quantity: 0)

    expect(allocation.valid?).to be_falsey
    expect(allocation.errors[:quantity]).to be_present
  end
end
