# frozen_string_literal: true

class AiAgent::Requests::CreatePurchaseOrderDraft
  def self.call(request)
    raise AiAgent::Requests::InvalidRequest, "申請対象が発注下書きと一致しません" unless
      request.source_type == "ProductVariant"

    variant = ProductVariant.includes(:product_registry).find(request.source_id)
    registry = variant.product_registry
    supplier = registry.default_supplier
    warehouse = Warehouse.default
    raise AiAgent::Requests::InvalidRequest, "既定仕入先または倉庫がありません" unless supplier && warehouse

    alert = Inventory::LowStockAlerts.all.find do |entry|
      entry[:product_variant].id == variant.id
    end
    raise AiAgent::Requests::InvalidRequest, "在庫下限は解消済みです" unless alert
    quantity = registry.low_stock_threshold - alert[:unallocated_quantity]
    raise AiAgent::Requests::InvalidRequest, "発注数量が不正です" unless quantity.positive?

    purchase_order = PurchaseOrder.new(
      supplier: supplier, warehouse: warehouse,
      order_date: Date.current, desired_delivery_date: 1.week.from_now.to_date
    )
    purchase_order.purchase_order_lines.build(
      product_variant: variant, quantity: quantity, unit_price: 0, tax_rate: variant.tax_rate
    )
    purchase_order.save!
    { record_type: "PurchaseOrder", record_id: purchase_order.id }
  end
end
