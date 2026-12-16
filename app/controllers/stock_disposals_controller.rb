# frozen_string_literal: true

# 在庫の廃棄（在庫にネストした単一リソース）。
# 業務処理は Inventory::StockDisposer に委ね、ここはパラメータ解釈と応答だけを行う。
class StockDisposalsController < ApplicationController
  before_action :set_stock

  def new
    render inertia: "stock_disposals/new", props: {
      stock: stock_info,
      disposal_reasons: DisposalReason.ordered.map { |reason|
        { id: reason.id, label: reason.label, expired: reason.expired? }
      }
    }
  end

  def create
    reason = DisposalReason.find_by(id: disposal_params[:disposal_reason_id])
    Inventory::StockDisposer.new(@stock).call(reason: reason, quantity: disposal_params[:quantity])
    redirect_to stocks_path
  rescue Inventory::StockDisposer::ReasonRequired, Inventory::StockDisposer::InvalidQuantity,
         Inventory::StockDisposer::ExceedsDisposable => e
    redirect_to new_stock_disposal_path(@stock), inertia: { errors: { base: e.message } }
  end

  private

  def set_stock
    @stock = Stock.includes(product_variant: :product, shelf: { location: :warehouse }).find(params[:stock_id])
  end

  def disposal_params
    params.require(:stock_disposal).permit(:disposal_reason_id, :quantity)
  end

  # 廃棄フォームの表示用情報（上限の判定はサーバー側の Inventory::StockDisposer が持つ。
  # ここは現在の在庫数・期限切れ数をそのまま渡すだけ）
  def stock_info
    {
      id: @stock.id,
      product_label: @stock.product_variant.sku_label,
      shelf_label: @stock.shelf.full_label,
      lot_number: @stock.lot_number,
      expiry_date: @stock.expiry_date&.iso8601,
      quantity: @stock.quantity,
      allocated_quantity: @stock.allocated_quantity,
      expired_quantity: @stock.expired_quantity
    }
  end
end
