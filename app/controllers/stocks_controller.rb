# frozen_string_literal: true

class StocksController < ApplicationController
  # 在庫一覧のページネーションは行ではなく「倉庫×商品」グループ単位
  GROUPS_PER_PAGE = 20

  def index
    filtered = Stock.search(code: params[:code], name: params[:name],
                            location_id: params[:location_id],
                            warehouse_id: params[:warehouse_id])

    # 倉庫 > 商品 の2階層でグループ化する（在庫管理の上位キーは倉庫）。
    # グループがページを跨がないよう、まずグループのキーだけを並び順どおりに数えてページ分だけ切り出す。
    grouped_keys = filtered
                   .reorder(Arel.sql("MIN(warehouses.code)"), Arel.sql("MIN(products.code)"))
                   .group("locations.warehouse_id", "stocks.product_id")
    total_count = grouped_keys.count.size
    page = [ params[:page].to_i, 1 ].max
    total_pages = [ (total_count / GROUPS_PER_PAGE.to_f).ceil, 1 ].max
    page_keys = grouped_keys.limit(GROUPS_PER_PAGE).offset((page - 1) * GROUPS_PER_PAGE)
                            .pluck("locations.warehouse_id", "stocks.product_id")

    stocks = filtered.where(product_id: page_keys.map(&:last),
                            locations: { warehouse_id: page_keys.map(&:first) }).to_a
    stocks_by_group = stocks.group_by { |stock| [ stock.warehouse.id, stock.product_id ] }
    summaries = ProductStock.where(product_id: stocks.map(&:product_id).uniq)
                  .index_by { |ps| [ ps.product_id, ps.warehouse_id ] }

    groups = page_keys.filter_map do |(warehouse_id, product_id)|
      product_stocks = stocks_by_group[[ warehouse_id, product_id ]]
      next unless product_stocks

      warehouse = product_stocks.first.warehouse
      product = product_stocks.first.product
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

    render inertia: "stocks/index", props: {
      groups: groups,
      pagination: { page: page, total_pages: total_pages, total_count: total_count },
      locations: Location.labeled_options,
      warehouses: Warehouse.labeled_options,
      filters: { code: params[:code] || "", name: params[:name] || "",
                 location_id: params[:location_id] || "", warehouse_id: params[:warehouse_id] || "" }
    }
  end

  def new
    render inertia: "stocks/new", props: {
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
      redirect_with_errors(new_stock_path, stock)
    end
  end

  def edit
    stock = Stock.includes(product: [], shelf: :location).find(params[:id])
    render inertia: "stocks/edit", props: {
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
      redirect_with_errors(edit_stock_path(stock), stock)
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
