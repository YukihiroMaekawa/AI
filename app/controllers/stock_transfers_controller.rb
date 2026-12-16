# frozen_string_literal: true

# 在庫移動の画面と実行。移動元（倉庫→ロケーション→棚→在庫）と移動先
# （倉庫→ロケーション→棚）の選択肢はサーバー側で絞り込み、移動可能量も
# サーバー側で算出して渡す（画面は表示と選択だけを行う）。
# 業務処理は Inventory::StockTransfer に委ね、ここはパラメータ解釈と応答だけを行う。
class StockTransfersController < ApplicationController
  def new
    render inertia: "stock_transfers/new", props: {
      warehouses: Warehouse.labeled_options,
      source: source_props,
      destination: destination_props
    }
  end

  def create
    source = Stock.find_by(id: transfer_params[:source_stock_id])
    if source.nil?
      return redirect_to new_stock_transfer_path,
                         inertia: { errors: { base: "移動元の在庫が選択されていません" } }
    end

    Inventory::StockTransfer.new(source).call(
      destination_shelf: Shelf.find_by(id: transfer_params[:destination_shelf_id]),
      quantity: transfer_params[:quantity]
    )
    redirect_to stocks_path
  rescue Inventory::StockTransfer::SameShelf, Inventory::StockTransfer::InvalidQuantity,
         Inventory::StockTransfer::ExceedsTransferable, Inventory::StockTransfer::DestinationNotFound => e
    redirect_to new_stock_transfer_path(stock_id: source.id,
                                        destination_shelf_id: transfer_params[:destination_shelf_id]),
                inertia: { errors: { base: e.message } }
  end

  private

  # フラットな JSON ボディは wrap_parameters で stock_transfer 配下にも
  # 入るため、両方の形を受け付ける（入庫確定と同じ方式）
  def transfer_params
    source = params[:stock_transfer].present? ? params[:stock_transfer] : params
    source.permit(:source_stock_id, :destination_shelf_id, :quantity)
  end

  # 移動元の選択状態。在庫一覧の行から来た場合は stock_id で、
  # 移動先のエラー戻りの場合は destination_shelf_id で、それぞれ
  # 上位の選択（倉庫・ロケーション・棚）を補完する
  def source_selection
    @source_selection ||= begin
      stock = Stock.find_by(id: params[:stock_id]) if params[:stock_id].present?
      {
        warehouse_id: selection_id(:source_warehouse_id) || stock&.warehouse&.id,
        location_id: selection_id(:source_location_id) || stock&.shelf&.location_id,
        shelf_id: selection_id(:source_shelf_id) || stock&.shelf_id,
        stock_id: selection_id(:source_stock_id) || stock&.id
      }
    end
  end

  def destination_selection
    @destination_selection ||= begin
      shelf = Shelf.find_by(id: params[:destination_shelf_id]) if params[:destination_shelf_id].present?
      {
        warehouse_id: selection_id(:destination_warehouse_id) || shelf&.location&.warehouse_id,
        location_id: selection_id(:destination_location_id) || shelf&.location_id,
        shelf_id: selection_id(:destination_shelf_id) || shelf&.id
      }
    end
  end

  def selection_id(key)
    params[key].presence&.to_i
  end

  def source_props
    selection = source_selection
    stock = selected_source_stock(selection[:stock_id])
    selection.merge(
      locations: location_options(selection[:warehouse_id]),
      shelves: shelf_options(selection[:location_id]),
      stocks: stock_options(selection[:shelf_id]),
      stock: stock && {
        id: stock.id,
        product_label: stock.product_variant.sku_label,
        warehouse_label: stock.warehouse.label,
        shelf_label: stock.shelf.full_label,
        quantity: stock.quantity,
        allocated_quantity: stock.allocated_quantity,
        transferable_quantity: stock.allocatable_quantity
      }
    )
  end

  def destination_props
    selection = destination_selection
    selection.merge(
      locations: location_options(selection[:warehouse_id]),
      shelves: shelf_options(selection[:location_id])
    )
  end

  def selected_source_stock(stock_id)
    return nil if stock_id.blank?

    Stock.includes(product_variant: :product, shelf: { location: :warehouse }).find_by(id: stock_id)
  end

  def location_options(warehouse_id)
    return [] if warehouse_id.blank?

    Location.where(warehouse_id: warehouse_id).ordered
            .map { |location| { id: location.id, label: location.label } }
  end

  def shelf_options(location_id)
    return [] if location_id.blank?

    Shelf.where(location_id: location_id).ordered
         .map { |shelf| { id: shelf.id, label: shelf.full_label } }
  end

  # 棚にある在庫の選択肢。移動可能量はサーバー側で算出してラベルに含める
  def stock_options(shelf_id)
    return [] if shelf_id.blank?

    Stock.includes(product_variant: :product).joins(product_variant: :product).where(shelf_id: shelf_id).order("products.code")
         .map do |stock|
           { id: stock.id,
             label: "#{stock.product_variant.sku_label}" \
                    "（在庫#{stock.quantity} / 引当済#{stock.allocated_quantity}" \
                    " / 移動可能#{stock.allocatable_quantity}）" }
         end
  end
end
