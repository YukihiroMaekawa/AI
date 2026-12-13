# frozen_string_literal: true

# 商品コード・商品名の部分一致で在庫を照会する
class AiAssistantTools::SearchStock < AiAssistantTools::Base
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
    keyword = args["keyword"]
    products = Product.ordered
    if keyword.present?
      pattern = "%#{escape_like(keyword)}%"
      products = products.where("code ILIKE :pattern OR name ILIKE :pattern", pattern: pattern)
    end
    products = products.limit(LIMIT).to_a
    totals = Stock.where(product_id: products.map(&:id)).group(:product_id).pluck(
      :product_id,
      Arel.sql("SUM(quantity)"), Arel.sql("SUM(allocated_quantity)"),
      Arel.sql("SUM(expired_quantity)")
    )
    allocatable = Stock.allocatable_totals_by_product
    {
      products: products.map do |product|
        row = totals.find { |entry| entry.first == product.id }
        {
          code: product.code, name: product.name,
          quantity: row ? row[1].to_i : 0,
          allocated_quantity: row ? row[2].to_i : 0,
          expired_quantity: row ? row[3].to_i : 0,
          allocatable_quantity: allocatable[product.id],
          low_stock_threshold: product.low_stock_threshold,
          price: product.price, tax_rate: product.tax_rate
        }
      end
    }
  end
end
