# frozen_string_literal: true

require "rails_helper"

RSpec.describe OrderLine do
  it "quantity must be a positive integer" do
    order = create_order_with_line(order_number: "ORD-LINE-001",
                                   product: products(:one), quantity: 1)

    [ 0, -1, 1.5, nil ].each do |quantity|
      line = order.order_lines.build(product_variant: product_variants(:two), quantity: quantity)
      expect(line.valid?).to be_falsey, "quantity=#{quantity.inspect} は無効なはず"
      expect(line.errors[:quantity]).to be_present
    end
  end

  it "the same product cannot appear twice in one order" do
    order = create_order_with_line(order_number: "ORD-LINE-002",
                                   product: products(:one), quantity: 1)

    duplicate = order.order_lines.build(product_variant: product_variants(:one), quantity: 1)

    expect(duplicate.valid?).to be_falsey
    expect(duplicate.errors[:product_variant_id]).to be_present
  end

  it "the same product can be ordered in different orders" do
    create_order_with_line(order_number: "ORD-LINE-003",
                           product: products(:one), quantity: 1)

    other = create_order_with_line(order_number: "ORD-LINE-004",
                                   product: products(:one), quantity: 2)
    expect(other.persisted?).to be_truthy
    expect(other.order_lines.size).to eq(1)
  end
end
