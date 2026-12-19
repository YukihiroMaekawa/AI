# frozen_string_literal: true

require "rails_helper"

RSpec.describe "Stocktakings" do
  it "starts, records counts, shows differences and completes" do
    warehouse = Warehouse.create!(code: "STK-REQ", name: "棚卸しリクエスト倉庫")
    data = create_stocked_product(code: "STK-REQ-001", quantity: 10, warehouse: warehouse)

    post stocktakings_path, params: { warehouse_id: warehouse.id }
    stocktaking = Stocktaking.last
    expect(response).to redirect_to(stocktaking_path(stocktaking))
    expect(stocktaking.stocktaking_lines.map(&:sku)).to eq([ "STK-REQ-001" ])

    get stocktaking_path(stocktaking)
    expect(response).to have_http_status(:success)
    expect(response.body).to include('"component":"stocktakings/show"')
    props = inertia_props.fetch("stocktaking")
    expect(props).to include("status_label" => "棚卸し中", "editable" => true,
                             "completable" => false, "cancellable" => true)
    expect(props.fetch("lines").first).to include(
      "book_quantity" => 10, "counted_quantity" => nil, "difference_label" => "未入力"
    )

    line = stocktaking.stocktaking_lines.first
    patch stocktaking_path(stocktaking),
          params: { lines: [ { id: line.id, counted_quantity: 8 } ] }
    expect(response).to redirect_to(stocktaking_path(stocktaking))
    expect(data[:stock].reload.quantity).to eq(10)

    get stocktaking_path(stocktaking)
    props = inertia_props.fetch("stocktaking")
    expect(props).to include("completable" => true, "difference_count" => 1)
    expect(props.fetch("lines").first).to include(
      "counted_quantity" => 8, "difference" => -2, "difference_label" => "-2"
    )

    post complete_stocktaking_path(stocktaking)
    expect(response).to redirect_to(stocktaking_path(stocktaking))
    expect(data[:stock].reload.quantity).to eq(8)
    expect(stocktaking.reload).to be_completed
    movement = StockMovement.where(sku: "STK-REQ-001", kind: "stocktaking").last
    expect(movement.quantity_delta).to eq(-2)
    expect(movement.quantity_after).to eq(8)
  end

  it "lists stocktakings with filters and cancels without touching stock" do
    warehouse = Warehouse.create!(code: "STK-REQ2", name: "棚卸し一覧倉庫")
    data = create_stocked_product(code: "STK-REQ-002", quantity: 5, warehouse: warehouse)
    stocktaking = Inventory::Stocktaking::Start.call(warehouse: warehouse)

    get stocktakings_path, params: { warehouse_id: warehouse.id, status: "counting" }
    expect(response).to have_http_status(:success)
    expect(response.body).to include('"component":"stocktakings/index"')
    expect(inertia_props.fetch("stocktakings").map { |row| row["id"] }).to eq([ stocktaking.id ])
    expect(inertia_props.fetch("statuses").map { |option| option["value"] })
      .to eq(Stocktaking::STATUSES.keys)

    post cancel_stocktaking_path(stocktaking)
    expect(response).to redirect_to(stocktaking_path(stocktaking))
    expect(stocktaking.reload).to be_cancelled
    expect(data[:stock].reload.quantity).to eq(5)
  end

  it "shows an error when completing below the allocated quantity" do
    warehouse = Warehouse.create!(code: "STK-REQ3", name: "棚卸し引当倉庫")
    data = create_stocked_product(code: "STK-REQ-003", quantity: 10,
                                  allocated_quantity: 6, warehouse: warehouse)
    stocktaking = Inventory::Stocktaking::Start.call(warehouse: warehouse)
    line = stocktaking.stocktaking_lines.first
    patch stocktaking_path(stocktaking),
          params: { lines: [ { id: line.id, counted_quantity: 4 } ] }

    post complete_stocktaking_path(stocktaking)

    expect(response).to redirect_to(stocktaking_path(stocktaking))
    expect(data[:stock].reload.quantity).to eq(10)
    expect(stocktaking.reload).to be_counting
  end


  it "shows an error when starting without a warehouse" do
    post stocktakings_path, params: { warehouse_id: "" }

    expect(response).to redirect_to(stocktakings_path)
    expect(Stocktaking.count).to eq(0)
  end

  it "shows errors for invalid counts and for cancelling after completion" do
    warehouse = Warehouse.create!(code: "STK-REQ5", name: "棚卸しエラー倉庫")
    create_stocked_product(code: "STK-REQ-005", quantity: 5, warehouse: warehouse)
    stocktaking = Inventory::Stocktaking::Start.call(warehouse: warehouse)
    line = stocktaking.stocktaking_lines.first

    patch stocktaking_path(stocktaking),
          params: { lines: [ { id: line.id, counted_quantity: -1 } ] }
    expect(response).to redirect_to(stocktaking_path(stocktaking))
    expect(line.reload.counted_quantity).to be_nil

    patch stocktaking_path(stocktaking),
          params: { lines: [ { id: line.id, counted_quantity: 8 } ] }
    get stocktaking_path(stocktaking)
    expect(inertia_props.fetch("stocktaking").fetch("lines").first)
      .to include("difference" => 3, "difference_label" => "+3")

    post complete_stocktaking_path(stocktaking)
    get stocktaking_path(stocktaking)
    props = inertia_props.fetch("stocktaking")
    expect(props["completed_at"]).to be_present
    expect(props).to include("editable" => false, "completable" => false,
                             "cancellable" => false)

    post cancel_stocktaking_path(stocktaking)
    expect(response).to redirect_to(stocktaking_path(stocktaking))
    expect(stocktaking.reload).to be_completed
  end

  it "shows the cancelled timestamp after cancellation" do
    warehouse = Warehouse.create!(code: "STK-REQ6", name: "棚卸し取消倉庫")
    create_stocked_product(code: "STK-REQ-006", quantity: 5, warehouse: warehouse)
    stocktaking = Inventory::Stocktaking::Start.call(warehouse: warehouse)

    post cancel_stocktaking_path(stocktaking)
    get stocktaking_path(stocktaking)

    props = inertia_props.fetch("stocktaking")
    expect(props["cancelled_at"]).to be_present
    expect(props).to include("status_label" => "取消済み", "editable" => false)
  end

  it "requires the stocktakings screen permission", :unauthenticated do
    sign_in_as(create_user_with_screens(%w[stocks]))

    get stocktakings_path

    expect(response).to have_http_status(:forbidden)
  end

  it "read-only permission cannot start, record, complete or cancel", :unauthenticated do
    warehouse = Warehouse.create!(code: "STK-REQ4", name: "棚卸し権限倉庫")
    create_stocked_product(code: "STK-REQ-004", quantity: 5, warehouse: warehouse)
    stocktaking = Inventory::Stocktaking::Start.call(warehouse: warehouse)
    sign_in_as(create_user_with_screens(%w[stocktakings], operations: %w[read]))

    get stocktakings_path
    expect(response).to have_http_status(:success)
    get stocktaking_path(stocktaking)
    expect(response).to have_http_status(:success)

    post stocktakings_path, params: { warehouse_id: warehouse.id }
    expect(response).to have_http_status(:forbidden)
    patch stocktaking_path(stocktaking), params: { lines: [] }
    expect(response).to have_http_status(:forbidden)
    post complete_stocktaking_path(stocktaking)
    expect(response).to have_http_status(:forbidden)
    post cancel_stocktaking_path(stocktaking)
    expect(response).to have_http_status(:forbidden)
    expect(stocktaking.reload).to be_counting
  end
end
