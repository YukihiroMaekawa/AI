# frozen_string_literal: true

require "rails_helper"

RSpec.describe "Stock placement suggestions" do
  def create_shipped_stock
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
    data[:stock].update!(quantity: 10, allocated_quantity: 2)
    [ data[:stock], near_shelf ]
  end

  it "shows source, destination, and transferable quantity" do
    source, destination = create_shipped_stock

    get stock_placement_suggestions_path, params: { period_days: 30 }

    expect(response).to have_http_status(:success)
    expect(inertia_component).to eq("stock_placement_suggestions/index")
    row = inertia_props.fetch("rows").sole
    expect(row).to include(
      "source_stock_id" => source.id,
      "destination_shelf_id" => destination.id,
      "source_shelf_label" => source.shelf.full_label,
      "destination_shelf_label" => destination.full_label,
      "quantity" => 8
    )
    expect(AuditLog.where(feature: "stock_placement_suggestions", action: "index")).to exist
  end

  it "confirms a current proposal through the stock-transfer ledger" do
    source, destination = create_shipped_stock
    proposal = Inventory::StockPlacementSuggestions.call(period_days: 30).proposals.sole

    post stock_placement_suggestions_path, params: {
      source_stock_id: proposal.source_stock.id,
      destination_shelf_id: proposal.destination_shelf.id,
      quantity: proposal.quantity,
      period_days: 30
    }

    expect(response).to redirect_to(stock_placement_suggestions_path(period_days: 30))
    expect(source.reload.quantity).to eq(2)
    moved_stock = Stock.find_by!(product_variant: source.product_variant,
                                 shelf: destination, expiry_date: source.expiry_date)
    expect(moved_stock.quantity).to eq(8)
    expect(StockMovement.where(kind: "transfer_out", shelf: source.shelf,
                               quantity_delta: -8)).to exist
    expect(StockMovement.where(kind: "transfer_in", shelf: destination,
                               quantity_delta: 8)).to exist
    expect(AuditLog.where(feature: "stock_placement_suggestions", action: "created")).to exist
  end

  it "rejects a proposal when its reviewed quantity is stale" do
    source, destination = create_shipped_stock
    proposal = Inventory::StockPlacementSuggestions.call(period_days: 30).proposals.sole

    post stock_placement_suggestions_path, params: {
      source_stock_id: proposal.source_stock.id,
      destination_shelf_id: proposal.destination_shelf.id,
      quantity: proposal.quantity + 1,
      period_days: 30
    }

    expect(response).to redirect_to(stock_placement_suggestions_path(period_days: 30))
    expect(source.reload.quantity).to eq(10)
    expect(Stock.find_by(product_variant: source.product_variant, shelf: destination)).to be_nil
  end
end
