# frozen_string_literal: true

# 需要予測に基づく仕入先別の発注提案と下書き登録。
class PurchaseOrderSuggestionsController < ApplicationController
  def index
    suggestions = PurchaseOrders::DemandForecastSuggestions.call(period_days: params[:period_days])
    render inertia: "purchase_order_suggestions/index", props: {
      period_days: suggestions.period_days,
      period_options: Reports::DemandForecast::PERIOD_OPTIONS,
      warehouse_id: (params[:warehouse_id].presence || Warehouse.default&.id).to_s,
      warehouses: Warehouse.labeled_options,
      groups: suggestions.groups.map do |group|
        {
          supplier_id: group.supplier.id,
          supplier_label: group.supplier.label,
          rows: group.rows.map { |row| PurchaseOrderSuggestionSerializer.row(row) }
        }
      end,
      no_history_rows: suggestions.no_history_rows.map { |row| PurchaseOrderSuggestionSerializer.excluded_row(row) },
      no_supplier_rows: suggestions.no_supplier_rows.map { |row| PurchaseOrderSuggestionSerializer.excluded_row(row) }
    }
  end

  def create
    purchase_order = PurchaseOrders::CreateForecastDraft.call(
      supplier_id: params[:supplier_id],
      warehouse_id: params[:warehouse_id],
      period_days: params[:period_days]
    )
    return redirect_to purchase_order_suggestions_path, alert: "発注対象がありません。需要予測を確認してください。" unless
      purchase_order

    redirect_to purchase_order_path(purchase_order)
  end
end
