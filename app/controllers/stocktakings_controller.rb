# frozen_string_literal: true

# 棚卸し画面（倉庫単位。一覧・開始・実数入力・確定・取消）。
# 差異の計算と確定可否の判定はモデル／サービス側が持ち、
# ここはパラメータ解釈・呼び出し・応答整形だけを行う。
class StocktakingsController < ApplicationController
  before_action :set_stocktaking, only: %i[show update complete cancel]

  def index
    stocktakings, pagination = paginate(Stocktaking.filtered(**filter_params_for(Stocktaking)))
    render inertia: "stocktakings/index", props: {
      stocktakings: stocktakings.map { |stocktaking| StocktakingSerializer.new(stocktaking).base },
      pagination: pagination,
      warehouses: Warehouse.labeled_options,
      statuses: Stocktaking.status_options,
      filters: filter_params_for(Stocktaking)
    }
  end

  def show
    render inertia: "stocktakings/show", props: {
      stocktaking: StocktakingSerializer.new(@stocktaking).with_lines
    }
  end

  # 棚卸しの開始（対象倉庫の在庫を明細へスナップショットする）
  def create
    warehouse = Warehouse.find_by(id: params[:warehouse_id])
    return redirect_to stocktakings_path, inertia: { errors: { base: "倉庫を選択してください" } } unless warehouse

    stocktaking = Inventory::Stocktaking::Start.call(warehouse: warehouse)
    redirect_to stocktaking_path(stocktaking)
  end

  # 実数の保存（在庫には触らない）
  def update
    Inventory::Stocktaking::RecordCounts.call(stocktaking: @stocktaking, counts: count_params)
    redirect_to stocktaking_path(@stocktaking)
  rescue Inventory::Stocktaking::InvalidOperation => e
    redirect_with_base_error(e.message)
  end

  # 確定（差異を在庫へ反映し、台帳にも記録する）
  def complete
    Inventory::Stocktaking::Complete.call(stocktaking: @stocktaking)
    redirect_to stocktaking_path(@stocktaking)
  rescue Inventory::Stocktaking::InvalidOperation => e
    redirect_with_base_error(e.message)
  end

  # 取消（在庫には触らない）
  def cancel
    Inventory::Stocktaking::Cancel.call(stocktaking: @stocktaking)
    redirect_to stocktaking_path(@stocktaking)
  rescue Inventory::Stocktaking::InvalidOperation => e
    redirect_with_base_error(e.message)
  end

  private

  def set_stocktaking
    @stocktaking = Stocktaking.includes(:warehouse, :stocktaking_lines).find(params[:id])
  end

  # 実数パラメータ [{ id:, counted_quantity: }, ...] を { 明細ID => 実数 } にする
  def count_params
    raw = params.permit(lines: %i[id counted_quantity])[:lines] || []
    raw.to_h { |line| [ line[:id], line[:counted_quantity] ] }
  end

  def redirect_with_base_error(message)
    redirect_to stocktaking_path(@stocktaking), inertia: { errors: { base: message } }
  end
end
