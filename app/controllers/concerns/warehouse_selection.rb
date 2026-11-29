# frozen_string_literal: true

# 引当で使う倉庫の決定ルール。
# パラメータ →（対象の注文があれば）注文に記録された倉庫 → 先頭の倉庫、の順で選ぶ。
# 注文を対象にしない画面（一覧）では注文のステップを飛ばす。
module WarehouseSelection
  extend ActiveSupport::Concern

  private

  def selected_warehouse(order: nil)
    Warehouse.find_by(id: params[:warehouse_id]) || order&.warehouse || Warehouse.ordered.first
  end
end
