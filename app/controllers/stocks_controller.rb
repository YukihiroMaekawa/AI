# frozen_string_literal: true

class StocksController < ApplicationController
  def index
    stocks = Stock.search(code: params[:code], name: params[:name],
                          location_id: params[:location_id],
                          warehouse_id: params[:warehouse_id]).to_a
    summaries = ProductStock.where(product_id: stocks.map(&:product_id).uniq)
                  .index_by { |ps| [ ps.product_id, ps.warehouse_id ] }

    # 倉庫 > 商品 の2階層でグループ化する（在庫管理の上位キーは倉庫）
    groups = stocks.group_by { |stock| [ stock.warehouse, stock.product ] }.map do |(warehouse, product), product_stocks|
      summary = summaries[[ product.id, warehouse.id ]]
      {
        warehouse: { id: warehouse.id, code: warehouse.code, name: warehouse.name },
        product: { id: product.id, code: product.code, name: product.name },
        total_quantity: summary&.quantity || 0,
        total_allocated: summary&.allocated_quantity || 0,
        total_available: summary&.available_quantity || 0,
        stocks: product_stocks.map { |stock| StockSerializer.new(stock).as_json }
      }
    end

    render inertia: {
      groups: groups,
      locations: Location.labeled_options,
      warehouses: Warehouse.labeled_options,
      filters: { code: params[:code] || "", name: params[:name] || "",
                 location_id: params[:location_id] || "", warehouse_id: params[:warehouse_id] || "" }
    }
  end

  def new
    render inertia: {
      stock: { product_id: "", shelf_id: "", quantity: 0 },
      products: Product.labeled_options,
      shelves: Shelf.labeled_options
    }
  end

  def create
    stock = Stock.new(stock_params)
    if stock.save
      redirect_to stocks_path
    else
      redirect_to new_stock_path, inertia: { errors: stock.errors.to_hash(true) }
    end
  end

  def edit
    stock = Stock.includes(product: [], shelf: :location).find(params[:id])
    render inertia: {
      stock: {
        id: stock.id,
        product_label: stock.product.label,
        shelf_label: stock.shelf.full_label,
        quantity: stock.quantity,
        allocated_quantity: stock.allocated_quantity
      }
    }
  end

  def update
    stock = Stock.find(params[:id])
    if stock.update(quantity: params.require(:stock)[:quantity])
      redirect_to stocks_path
    else
      redirect_to edit_stock_path(stock), inertia: { errors: stock.errors.to_hash(true) }
    end
  end

  def destroy
    Stock.find(params[:id]).destroy!
    redirect_to stocks_path
  end

  private

  def stock_params
    params.require(:stock).permit(:product_id, :shelf_id, :quantity)
  end
end
