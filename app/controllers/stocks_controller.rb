# frozen_string_literal: true

class StocksController < ApplicationController
  def index
    filtered = Stock.search(**filter_params_for(Stock))
    # ページネーションは行ではなく「倉庫×SKU」グループ単位（Inventory::StockGroupPaginator）
    paginator = Inventory::StockGroupPaginator.new(filtered, page: params[:page])
    # 在庫アラートの判定はSKU単位（全倉庫合計）なので、グループへフラグとして渡す
    alerts = Inventory::LowStockAlerts.all.index_by { |alert| alert[:product_variant].id }
    groups = paginator.groups.map do |group|
      alert = alerts[group[:product_variant][:id]]
      group.merge(
        stocks: group[:stocks].map { |stock| StockSerializer.new(stock).as_json },
        low_stock_alert: alert && {
          unallocated_quantity: alert[:unallocated_quantity],
          low_stock_threshold: alert[:product_variant].product_registry.low_stock_threshold
        }
      )
    end

    render inertia: "stocks/index", props: {
      groups: groups,
      pagination: paginator.pagination,
      locations: Location.labeled_options,
      warehouses: Warehouse.labeled_options,
      filters: filter_params_for(Stock)
    }
  end

  def new
    render inertia: "stocks/new", props: {
      stock: { product_variant_id: "", shelf_id: "", quantity: 0, expiry_date: "" },
      product_variants: ProductVariant.sku_options,
      shelves: Shelf.labeled_options
    }
  end

  # 同じSKU・棚・賞味期限の在庫が既にあれば、そのロットへ合算する
  # （ロットは「SKU × 棚 × 賞味期限」で一意のため）
  def create
    Stock.add_to_lot!(product_variant_id: stock_params[:product_variant_id],
                      shelf_id: stock_params[:shelf_id],
                      expiry_date: stock_params[:expiry_date].presence,
                      quantity: stock_params[:quantity])
    redirect_to stocks_path
  rescue ActiveRecord::RecordInvalid => e
    redirect_with_errors(new_stock_path, e.record)
  end

  def edit
    stock = Stock.includes(product_variant: :product, shelf: :location).find(params[:id])
    render inertia: "stocks/edit", props: {
      stock: {
        id: stock.id,
        product_label: stock.product_variant.sku_label,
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
    params.require(:stock).permit(:product_variant_id, :shelf_id, :quantity, :expiry_date)
  end

  def update_params
    permitted = params.require(:stock).permit(:quantity, :expiry_date)
    permitted[:expiry_date] = permitted[:expiry_date].presence if permitted.key?(:expiry_date)
    permitted
  end
end
