# frozen_string_literal: true

# SKU・販売用商品CD・商品コード・商品名の部分一致で在庫を照会する
class AiAssistant::Tools::SearchStock < AiAssistant::Tools::Base
  def self.definition
    {
      name: "search_stock",
      description: "SKU・販売用商品CD・商品コード・商品名の部分一致で在庫を照会する（在庫数・引当済み数・引当可能数・期限切れ数）",
      parameters: {
        type: "OBJECT",
        properties: {
          keyword: { type: "STRING", description: "SKU・販売用商品CD・商品コード・商品名の一部。省略すると全SKU" }
        }
      }
    }
  end

  def call
    variants = matching_variants
    totals = stock_totals(variants)
    allocatable = Stock.allocatable_totals_by_product_variant(product_variant_ids: variants.map(&:id))
    { products: variants.map { |variant| row_for(variant, totals, allocatable) } }
  end

  private

  def matching_variants
    keyword = args["keyword"]
    variants = ProductVariant.inventory_managed.with_product_and_registry.ordered_by_sku
    if keyword.present?
      pattern = "%#{escape_like(keyword)}%"
      variants = variants.joins(:product).where(
        "product_variants.sku ILIKE :pattern OR product_variants.sales_code ILIKE :pattern "         "OR products.code ILIKE :pattern OR products.name ILIKE :pattern "         "OR product_variants.color ILIKE :pattern OR product_variants.size ILIKE :pattern",
        pattern: pattern
      )
    end
    variants.limit(LIMIT).to_a
  end

  # SKUごとの在庫合計（在庫数・引当済み数・期限切れ数）
  def stock_totals(variants)
    Stock.where(product_variant_id: variants.map(&:id)).group(:product_variant_id).pluck(
      :product_variant_id,
      Arel.sql("SUM(quantity)"), Arel.sql("SUM(allocated_quantity)"),
      Arel.sql("SUM(expired_quantity)")
    )
  end

  def row_for(variant, totals, allocatable)
    row = totals.find { |entry| entry.first == variant.id } || []
    {
      sku: variant.sku, sales_code: variant.sales_code,
      product_code: variant.product_code, name: variant.product_name,
      color: variant.color, size: variant.size,
      quantity: row[1].to_i,
      allocated_quantity: row[2].to_i,
      expired_quantity: row[3].to_i,
      allocatable_quantity: allocatable[variant.id],
      low_stock_threshold: variant.product_registry.low_stock_threshold,
      price: variant.price, tax_rate: variant.tax_rate
    }
  end
end
