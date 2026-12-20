# frozen_string_literal: true

# 発注提案の確認後、最新の需要予測を使って仕入先別の下書きを登録する。
class PurchaseOrders::CreateForecastDraft
  def self.call(supplier_id:, warehouse_id:, period_days:)
    suggestions = PurchaseOrders::DemandForecastSuggestions.call(period_days: period_days)
    group = suggestions.groups.find { |item| item.supplier.id == supplier_id.to_i }
    return unless group

    warehouse = Warehouse.find_by(id: warehouse_id)
    return unless warehouse

    PurchaseOrder.transaction do
      purchase_order = PurchaseOrder.new(
        supplier: group.supplier,
        warehouse: warehouse,
        order_date: Time.zone.today,
        desired_delivery_date: Time.zone.today + 7
      )
      purchase_order.build_lines(group.rows.map do |row|
        variant = row.product_variant
        {
          product_variant_id: variant.id,
          quantity: row.order_quantity,
          unit_price: variant.price.to_i,
          tax_rate: variant.tax_rate
        }
      end)
      purchase_order.save!
      purchase_order
    end
  end
end
