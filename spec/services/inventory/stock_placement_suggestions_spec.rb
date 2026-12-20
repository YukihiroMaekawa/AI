# frozen_string_literal: true

require "rails_helper"

RSpec.describe Inventory::StockPlacementSuggestions do
  def create_shipped_stock(quantity:, allocated_quantity:)
    warehouse = warehouses(:main)
    suffix = SecureRandom.hex(3).upcase
    near_location = Location.create!(warehouse: warehouse, code: "NEAR-#{suffix}",
                                    name: "出荷口近く", priority: 10)
    near_shelf = Shelf.create!(location: near_location, code: "001", name: "近い棚")
    far_location = Location.create!(warehouse: warehouse, code: "FAR-#{suffix}",
                                   name: "出荷口遠く", priority: 90)
    far_shelf = Shelf.create!(location: far_location, code: "001", name: "遠い棚")
    data = create_stocked_product(code: "PLACE-#{suffix}", quantity: 30,
                                  warehouse: warehouse, shelf: far_shelf)
    order = create_packed_order(order_number: "ORD-PLACE-#{suffix}",
                                product: data[:product], quantity: 4,
                                warehouse: warehouse, inspect: true)
    Shipping::BoxShipper.new(order.shipment_boxes.first).call
    data[:stock].update!(quantity: quantity, allocated_quantity: allocated_quantity)
    [ data[:stock], near_shelf ]
  end

  it "proposes moving only transferable stock to the nearest shelf" do
    source, destination = create_shipped_stock(quantity: 10, allocated_quantity: 2)

    result = described_class.call(period_days: 30)

    expect(result.period_days).to eq(30)
    expect(result.proposals.size).to eq(1)
    proposal = result.proposals.first
    expect(proposal.source_stock).to eq(source)
    expect(proposal.destination_shelf).to eq(destination)
    expect(proposal.net_shipped_quantity).to eq(4)
    expect(proposal.quantity).to eq(8)
  end

  it "does not propose stock that is entirely allocated" do
    create_shipped_stock(quantity: 10, allocated_quantity: 10)

    expect(described_class.call(period_days: 30).proposals).to be_empty
  end
end
