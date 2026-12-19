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

  # 数量の変更は在庫調整として台帳に記録する（賞味期限だけの変更は記録しない）
  def update
    stock = Stock.find(params[:id])
    quantity_before = stock.quantity
    updated = Stock.transaction do
      next false unless stock.update(update_params)

      Inventory::StockMovementRecorder.call(stock: stock, kind: "adjustment",
                                            quantity_delta: stock.quantity - quantity_before)
      true
    end
    return redirect_with_errors(edit_stock_path(stock), stock) unless updated

    redirect_to stocks_path
  end

  # 在庫行の削除は残数量分の在庫調整として台帳に記録してから消す
  def destroy
    stock = Stock.find(params[:id])
    Stock.transaction do
      Inventory::StockMovementRecorder.call(stock: stock, kind: "adjustment",
                                            quantity_delta: -stock.quantity,
                                            quantity_after: 0,
                                            reference_label: "在庫削除")
      raise ActiveRecord::Rollback unless stock.destroy
    end
    return redirect_to stocks_path if stock.destroyed?

    redirect_to stocks_path, inertia: { errors: { base: stock.errors[:base].first } }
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
