# frozen_string_literal: true

# 商品CSVのエクスポート。
# 列定義は商品CSV取り込み（Products::ProductCsvImporter::HEADERS）と同一で、
# 取り込んだCSVをそのまま取り込み直せる往復可能な形にする。
# 商品1件につき商品特性（販売用商品CD・SKU）単位で1行ずつ出す
# （取り込みの商品コードによるグループ化と対になる）。
# 商品画像はCSVの対象外のため出力しない。
class Products::ProductCsvExporter < BaseCsvExporter
  HEADERS = Products::ProductCsvImporter::HEADERS

  private

  def rows_for(product)
    # 出力順を安定させるため、特性は販売用商品CD順に並べる
    product.product_variants.sort_by(&:sales_code).map do |variant|
      registry = variant.product_registry
      plan = product.product_plan
      [
        product.code, product.name, plan&.code, plan&.name,
        plan&.sales_start_on.to_s, plan&.sales_end_on.to_s,
        variant.sales_code, variant.sku, variant.color, variant.size,
        variant.price, variant.tax_rate,
        registry.category, registry.weight_grams, registry.packing_type,
        registry.mail_delivery, registry.cool_delivery,
        registry.hazardous, registry.fragile,
        registry.volume_rate, registry.low_stock_threshold,
        registry.default_supplier&.code, registry.coupon
      ]
    end
  end
end
