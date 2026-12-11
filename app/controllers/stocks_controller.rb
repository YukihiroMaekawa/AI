# frozen_string_literal: true

class StocksController < ApplicationController
  def index
    filtered = Stock.search(code: params[:code], name: params[:name],
                            location_id: params[:location_id],
                            warehouse_id: params[:warehouse_id])
    # ページネーションは行ではなく「倉庫×商品」グループ単位（StockGroupPaginator）
    paginator = StockGroupPaginator.new(filtered, page: params[:page])
    # 在庫アラートの判定は商品単位（全倉庫合計）なので、グループへフラグとして渡す
    alerts = Product.low_stock_alerts.index_by { |alert| alert[:product].id }
    groups = paginator.groups.map do |group|
      alert = alerts[group[:product][:id]]
      group.merge(
        stocks: group[:stocks].map { |stock| StockSerializer.new(stock).as_json },
        low_stock_alert: alert && {
          unallocated_quantity: alert[:unallocated_quantity],
          low_stock_threshold: alert[:product].low_stock_threshold
        }
      )
    end

    render inertia: "stocks/index", props: {
      groups: groups,
      pagination: paginator.pagination,
      locations: Location.labeled_options,
      warehouses: Warehouse.labeled_options,
      filters: { code: params[:code] || "", name: params[:name] || "",
                 location_id: params[:location_id] || "", warehouse_id: params[:warehouse_id] || "" }
    }
  end

  def new
    render inertia: "stocks/new", props: {
      stock: { product_id: "", shelf_id: "", quantity: 0, expiry_date: "" },
      products: Product.labeled_options,
      shelves: Shelf.labeled_options
    }
  end

  # 同じ商品・棚・賞味期限の在庫が既にあれば、そのロットへ合算する
  # （ロットは「商品 × 棚 × 賞味期限」で一意のため）
  def create
    stock = Stock.lot_for(product_id: stock_params[:product_id],
                          shelf_id: stock_params[:shelf_id],
                          expiry_date: stock_params[:expiry_date].presence)
    if stock
      stock.quantity += stock_params[:quantity].to_i
    else
      stock = Stock.new(stock_params)
    end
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
        lot_number: stock.lot_number,
        expiry_date: stock.expiry_date&.iso8601 || "",
        quantity: stock.quantity,
        allocated_quantity: stock.allocated_quantity,
        expired_quantity: stock.expired_quantity
      }
    }
  end

  def update
    stock = Stock.find(params[:id])
    if stock.update(update_params)
      redirect_to stocks_path
    else
      redirect_with_errors(edit_stock_path(stock), stock)
    end
  end

  def destroy
    destroy_and_redirect(Stock.find(params[:id]), stocks_path)
  end

  private

  def stock_params
    params.require(:stock).permit(:product_id, :shelf_id, :quantity, :expiry_date)
  end

  def update_params
    permitted = params.require(:stock).permit(:quantity, :expiry_date)
    permitted[:expiry_date] = permitted[:expiry_date].presence if permitted.key?(:expiry_date)
    permitted
  end
end
