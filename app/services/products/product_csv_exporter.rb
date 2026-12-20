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
      values = column_values(product, variant)
      # 列の並びは HEADERS が正。値の無い列があれば fetch で落として
      # 列定義と値のずれを静かな破壊にしない
      HEADERS.map { |header| values.fetch(header) }
    end
  end

  # 列名 => 値。特性・戸籍の項目は Products::ProductFields の
  # 項目リストから引く（項目を足したら自動で出力される）
  def column_values(product, variant)
    registry = variant.product_registry
    plan = product.product_plan
    values = {
      "product_code" => product.code,
      "product_name" => product.name,
      "product_plan_code" => plan&.code,
      "product_plan_name" => plan&.name,
      "artist_code" => plan&.artist&.code,
      "sales_type" => plan&.sales_type,
      "ticket_issuance_method" => plan&.ticket_issuance_method,
      "sales_start_on" => plan&.sales_start_on.to_s,
      "sales_end_on" => plan&.sales_end_on.to_s,
      "venue_code" => product.venue&.code,
      Products::ProductFields::DEFAULT_SUPPLIER_CODE_FIELD.to_s => registry.default_supplier&.code
    }
    Products::ProductFields::VARIANT_FIELDS.each do |field|
      values[field.to_s] = variant.public_send(field)
    end
    Products::ProductFields::REGISTRY_FIELDS.each do |field|
      values[field.to_s] = registry.public_send(field)
    end
    values
  end
end
