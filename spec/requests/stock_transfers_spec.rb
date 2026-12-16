# frozen_string_literal: true

require "rails_helper"

RSpec.describe "Stock transfers" do
  describe "GET new" do
    it "shows the transfer form with warehouse options" do
      get new_stock_transfer_path

      expect(response).to have_http_status(:success)
      expect(response.body).to include("MAIN メイン倉庫")
      expect(response.body).to include("SUB サブ倉庫")
    end

    it "preselects the source from stock_id and shows the transferable quantity" do
      stock = stocks(:a_001)
      stock.update!(allocated_quantity: 3)

      get new_stock_transfer_path(stock_id: stock.id)

      expect(response).to have_http_status(:success)
      expect(response.body).to include("SKU-001 商品A")
      # 在庫10 − 引当済3 = 移動可能7 がサーバー側で算出されて表示される
      expect(response.body).to include("移動可能7")
    end

    it "narrows the source options by the cascade selection" do
      get new_stock_transfer_path(
        source_warehouse_id: warehouses(:main).id,
        source_location_id: locations(:a001).id,
        source_shelf_id: shelves(:a001_001).id
      )

      expect(response).to have_http_status(:success)
      expect(response.body).to include("A001 第1倉庫 / 棚001")
      expect(response.body).to include("SKU-001 商品A")
    end
    it "destination cascade starts empty and narrows by warehouse then location" do
      get new_stock_transfer_path
      destination = inertia_props.fetch("destination")
      expect(destination.fetch("locations")).to eq([])
      expect(destination.fetch("shelves")).to eq([])

      get new_stock_transfer_path(destination_warehouse_id: warehouses(:main).id)
      destination = inertia_props.fetch("destination")
      expect(destination.fetch("locations").map { |l| l["label"] })
        .to eq([ "A001 第1倉庫", "A002 第2倉庫" ])
      expect(destination.fetch("shelves")).to eq([])

      get new_stock_transfer_path(destination_warehouse_id: warehouses(:main).id,
                                  destination_location_id: locations(:a001).id)
      destination = inertia_props.fetch("destination")
      expect(destination.fetch("shelves").map { |shelf| shelf["id"] })
        .to eq([ shelves(:a001_001).id, shelves(:a001_002).id ])
    end

    it "destination shelf preselection completes the upper cascade" do
      get new_stock_transfer_path(destination_shelf_id: shelves(:a002_001).id)

      destination = inertia_props.fetch("destination")
      expect(destination.fetch("warehouse_id")).to eq(warehouses(:main).id)
      expect(destination.fetch("location_id")).to eq(locations(:a002).id)
      expect(destination.fetch("shelf_id")).to eq(shelves(:a002_001).id)
      expect(destination.fetch("shelves").map { |shelf| shelf["id"] })
        .to eq([ shelves(:a002_001).id ])
    end

    it "unknown destination ids yield empty options" do
      get new_stock_transfer_path(destination_warehouse_id: 999_999,
                                  destination_location_id: 999_999)

      destination = inertia_props.fetch("destination")
      expect(destination.fetch("locations")).to eq([])
      expect(destination.fetch("shelves")).to eq([])
    end
  end

  describe "POST create" do
    it "moves the quantity to the destination shelf and redirects to the stock list" do
      source = stocks(:a_001)
      destination = stocks(:a_002)

      post stock_transfers_path, params: {
        source_stock_id: source.id, destination_shelf_id: shelves(:a001_002).id, quantity: 4
      }

      expect(response).to redirect_to(stocks_path)
      expect(source.reload.quantity).to eq(6)
      expect(destination.reload.quantity).to eq(24)
    end

    it "accepts a flat JSON body like the Inertia form sends" do
      source = stocks(:a_001)

      post stock_transfers_path, params: {
        source_stock_id: source.id, destination_shelf_id: shelves(:a001_002).id, quantity: 2
      }, as: :json

      expect(response).to redirect_to(stocks_path)
      expect(source.reload.quantity).to eq(8)
    end

    it "creates the destination stock when the shelf has none for the product" do
      source = stocks(:a_001)

      post stock_transfers_path, params: {
        source_stock_id: source.id, destination_shelf_id: shelves(:a002_001).id, quantity: 3
      }

      expect(response).to redirect_to(stocks_path)
      expect(Stock.find_by!(product_variant: product_variants(:one), shelf: shelves(:a002_001)).quantity).to eq(3)
    end

    it "rejects a quantity above the transferable quantity with a reason and changes nothing" do
      source = stocks(:a_001)
      source.update!(allocated_quantity: 3)
      destination = stocks(:a_002)

      post stock_transfers_path, params: {
        source_stock_id: source.id, destination_shelf_id: shelves(:a001_002).id, quantity: 8
      }

      expect(response).to redirect_to(new_stock_transfer_path(stock_id: source.id,
                                                             destination_shelf_id: shelves(:a001_002).id))
      expect(source.reload.quantity).to eq(10)
      expect(destination.reload.quantity).to eq(20)
    end

    it "rejects a move to the same shelf" do
      source = stocks(:a_001)

      post stock_transfers_path, params: {
        source_stock_id: source.id, destination_shelf_id: shelves(:a001_001).id, quantity: 1
      }

      expect(response).to redirect_to(new_stock_transfer_path(stock_id: source.id,
                                                             destination_shelf_id: shelves(:a001_001).id))
      expect(source.reload.quantity).to eq(10)
    end

    it "rejects when no source stock is selected" do
      post stock_transfers_path, params: {
        destination_shelf_id: shelves(:a001_002).id, quantity: 1
      }

      expect(response).to redirect_to(new_stock_transfer_path)
    end
  end
end
