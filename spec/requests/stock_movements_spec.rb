# frozen_string_literal: true

require "rails_helper"

RSpec.describe "Stock movements" do
  it "lists movements with labels and filters" do
    variant = create_product(code: "SKU-MOV-REQ")
    Stock.add_to_lot!(product_variant_id: variant.id, shelf_id: shelves(:a001_001).id,
                      expiry_date: nil, quantity: 8)

    get stock_movements_path

    expect(response).to have_http_status(:success)
    expect(response.body).to include('"component":"stock_movements/index"')
    movements = inertia_props.fetch("movements")
    expect(movements.size).to eq(1)
    expect(movements.first).to include(
      "kind_label" => "在庫登録",
      "sku" => "SKU-MOV-REQ",
      "quantity_delta" => 8,
      "quantity_delta_label" => "+8",
      "quantity_after" => 8
    )
    expect(inertia_props.fetch("kind_options").map { |option| option["value"] })
      .to eq(StockMovement::KINDS.keys)

    get stock_movements_path, params: { kind: "shipment" }
    expect(inertia_props.fetch("movements")).to be_empty

    get stock_movements_path, params: { code: "MOV-REQ" }
    expect(inertia_props.fetch("movements").size).to eq(1)
  end

  it "records an adjustment when the stock quantity is edited" do
    data = create_stocked_product(code: "SKU-MOV-ADJ", quantity: 10)

    patch stock_path(data[:stock]), params: { stock: { quantity: 7 } }

    expect(response).to redirect_to(stocks_path)
    movement = StockMovement.where(sku: "SKU-MOV-ADJ").last
    expect(movement.kind).to eq("adjustment")
    expect(movement.quantity_delta).to eq(-3)
    expect(movement.quantity_after).to eq(7)
  end

  it "does not record when only the expiry date is edited" do
    data = create_stocked_product(code: "SKU-MOV-EXP", quantity: 10)

    patch stock_path(data[:stock]),
          params: { stock: { quantity: 10, expiry_date: "2027-01-31" } }

    expect(response).to redirect_to(stocks_path)
    expect(StockMovement.where(sku: "SKU-MOV-EXP")).to be_empty
  end

  it "records the remaining quantity when the stock row is destroyed" do
    data = create_stocked_product(code: "SKU-MOV-DELREQ", quantity: 6)

    delete stock_path(data[:stock])

    expect(response).to redirect_to(stocks_path)
    expect(Stock.find_by(id: data[:stock].id)).to be_nil
    movement = StockMovement.where(sku: "SKU-MOV-DELREQ").last
    expect(movement.kind).to eq("adjustment")
    expect(movement.quantity_delta).to eq(-6)
    expect(movement.quantity_after).to eq(0)
    expect(movement.reference_label).to eq("在庫削除")
  end

  it "requires the stock_movements screen permission", :unauthenticated do
    sign_in_as(create_user_with_screens(%w[stocks]))

    get stock_movements_path

    expect(response).to have_http_status(:forbidden)
  end

  it "allows a user with only read permission on the screen", :unauthenticated do
    sign_in_as(create_user_with_screens(%w[stock_movements], operations: %w[read]))

    get stock_movements_path

    expect(response).to have_http_status(:success)
  end
end
