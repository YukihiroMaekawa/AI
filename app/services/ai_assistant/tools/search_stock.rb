# frozen_string_literal: true

# 商品コード・商品名の部分一致で在庫を照会する
class AiAssistant::Tools::SearchStock < AiAssistant::Tools::Base
  def self.definition
    {
      name: "search_stock",
      description: "商品コード・商品名の部分一致で在庫を照会する（在庫数・引当済み数・引当可能数・期限切れ数）",
      parameters: {
        type: "OBJECT",
        properties: {
          keyword: { type: "STRING", description: "商品コードまたは商品名の一部。省略すると全商品" }
        }
      }
    }
  end

  def call
    products = matching_products
    totals = stock_totals(products)
    allocatable = Stock.allocatable_totals_by_product(product_ids: products.map(&:id))
    { products: products.map { |product| row_for(product, totals, allocatable) } }
  end

  private

  def matching_products
    keyword = args["keyword"]
    products = Product.ordered
    if keyword.present?
      pattern = "%#{escape_like(keyword)}%"
      products = products.where("code ILIKE :pattern OR name ILIKE :pattern", pattern: pattern)
    end
    products.limit(LIMIT).to_a
  end

  # 商品ごとの在庫合計（在庫数・引当済み数・期限切れ数）
  def stock_totals(products)
    Stock.where(product_id: products.map(&:id)).group(:product_id).pluck(
      :product_id,
      Arel.sql("SUM(quantity)"), Arel.sql("SUM(allocated_quantity)"),
      Arel.sql("SUM(expired_quantity)")
    )
  end

  def row_for(product, totals, allocatable)
    row = totals.find { |entry| entry.first == product.id } || []
    {
      code: product.code, name: product.name,
      quantity: row[1].to_i,
      allocated_quantity: row[2].to_i,
      expired_quantity: row[3].to_i,
      allocatable_quantity: allocatable[product.id],
      low_stock_threshold: product.low_stock_threshold,
      price: product.price, tax_rate: product.tax_rate
    }
  end
end
