# frozen_string_literal: true

# 在庫移動台帳の一覧。在庫数量が変わるたびに記録された行を、
# SKU・種別・日付範囲で絞り込んで新しい順に表示する。参照専用で、
# 台帳の追加・編集・削除は画面からは行わない。
class StockMovementsController < ApplicationController
  def index
    movements, pagination = paginate(StockMovement.filtered(**filter_params_for(StockMovement)))
    render inertia: "stock_movements/index", props: {
      movements: movements.map { |movement| StockMovementSerializer.new(movement).base },
      pagination: pagination,
      filters: filter_params_for(StockMovement),
      kind_options: StockMovement.kind_options
    }
  end
end
