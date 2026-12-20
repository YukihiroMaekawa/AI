# frozen_string_literal: true

# 発注提案画面用に需要予測の行を整形する。
class PurchaseOrderSuggestionSerializer
  def self.row(row)
    variant = row.product_variant
    {
      sku: variant.sku,
      product_name: variant.product_name,
      forecast_demand: row.forecast_demand,
      allocatable_stock: row.allocatable_stock,
      order_quantity: row.order_quantity,
      unit_price: variant.price,
      tax_rate: variant.tax_rate
    }
  end

  def self.excluded_row(row)
    {
      sku: row.product_variant.sku,
      product_name: row.product_variant.product_name
    }
  end
end
