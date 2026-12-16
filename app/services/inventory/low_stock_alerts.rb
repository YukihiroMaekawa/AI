# frozen_string_literal: true

# 在庫アラート対象のSKU（商品戸籍に在庫下限数を設定したSKUのうち、
# 全倉庫合計の未引当数が下限を下回るもの）。
# 未引当数は「在庫数 − 引当済み数。期限切れ分を含み、ロット単位の
# 0丸めもしない」で、真実はSKU×倉庫の集計（product_variant_stocks）側にある。
# 下限は商品戸籍、数量は集計テーブルが持ち、商品特性は結合のハブに過ぎないため、
# 判定は在庫ドメインのここが持つ。読み取り専用。
class Inventory::LowStockAlerts
  # 在庫アラート対象のSKU一覧をSKU順で返す
  def self.all(limit: nil)
    scope = alert_scope
              .select("product_variants.*",
                      "COALESCE(SUM(product_variant_stocks.quantity - " \
                      "product_variant_stocks.allocated_quantity), 0) " \
                      "AS unallocated_quantity_value")
              .ordered_by_sku
    scope = scope.limit(limit) if limit
    scope.map do |variant|
      { product_variant: variant,
        unallocated_quantity: variant.unallocated_quantity_value.to_i }
    end
  end

  def self.count
    ProductVariant.from(alert_scope.select("product_variants.id"), :product_variants).count
  end

  def self.alert_scope
    ProductVariant.joins(:product_registry)
                  .where.not(product_registries: { low_stock_threshold: nil })
                  .left_joins(:product_variant_stocks)
                  .group("product_variants.id", "product_registries.low_stock_threshold")
                  .having("COALESCE(SUM(product_variant_stocks.quantity - " \
                          "product_variant_stocks.allocated_quantity), 0) " \
                          "< product_registries.low_stock_threshold")
  end
  private_class_method :alert_scope
end
