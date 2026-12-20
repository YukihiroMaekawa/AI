# frozen_string_literal: true

# 商品CSVの一括取り込み（登録・更新）。
# 1行が商品特性（販売用商品CD・SKU）1件で、同じ商品コードの行は
# 1つの商品にまとめる。商品・商品企画の項目はグループの先頭行の値を使う。
# 単位の正は画面・APIと同じ: 商品は商品コード、注文側は販売用商品CD、
# 在庫・入庫・発注側はSKU。特性の一致判定も商品APIと同じく
# 販売用商品CDまたはSKUで行う。
#
# 登録・更新の判定:
# - 商品コードが既存なら商品を更新し、無ければ新規登録する
# - 特性は販売用商品CDまたはSKUが既存特性に一致すればその特性を更新し、
#   一致しなければ新規特性として追加する。CSVに無い既存特性は削除しない
#   （部分更新を許すため。特性の削除は画面で行う）
# - 商品企画コードを指定すると企画を登録・更新して商品に紐付ける。
#   空欄なら企画なしにする。既定仕入先はコードで解決するだけ（登録しない）
# - 商品画像はCSVの対象外（既存画像はそのまま残る）
#
# エラー処理は注文・入庫予定CSVと同じ作法: 特性行の不正はその行だけ
# スキップし、商品・企画などヘッダー項目の不正はグループごとスキップして
# 理由を記録する。取り込み上限・テンプレートは BaseCsvImporter が正。
# 行→属性ハッシュの組み立てと検証は Products::ProductCsvRowParser へ委譲し、
# ここは事前読み込み・グループ化・保存・件数集計を担う。
class Products::ProductCsvImporter < BaseCsvImporter
  # 列定義の正は Products::ProductFields（商品API・画面フォームと共用）
  HEADERS = Products::ProductFields::CSV_HEADERS

  # グループ化のキーになる商品コード列
  GROUP_KEY = "product_code"

  TEMPLATE_ROWS = [
    [ "0001", "洋服", "2026-SPRING", "2026春物", "", "standard", "",
      "2026-03-01", "2026-05-31", "",
      "0001-1", "1111", "白", "100", "", 1500, 10,
      "衣類", 300, "small", 100, false, false, false, false, 20, 5, "SUP-001", false, true, false ],
    [ "0001", "洋服", "2026-SPRING", "2026春物", "", "standard", "",
      "2026-03-01", "2026-05-31", "",
      "0001-2", "2222", "白", "110", "", 1600, 10,
      "衣類", 330, "small", 100, false, false, false, false, 20, 5, "SUP-001", false, false, false ]
  ].freeze

  private

  # 商品CSVは既存更新があるため、注文・入庫予定の「重複スキップ」骨格ではなく
  # グループごとに登録・更新する（上限・ヘッダー検証は基底クラスが担う）
  def import_table(table, result)
    preload_references(table)
    @row_parser = Products::ProductCsvRowParser.new(
      plans_by_code: @plans_by_code, suppliers_by_code: @suppliers_by_code,
      variants_by_sales_code: @variants_by_sales_code, variants_by_sku: @variants_by_sku,
      artists_by_code: @artists_by_code, venues_by_code: @venues_by_code,
      sales_units_by_plan_code: @sales_units_by_plan_code
    )
    group_rows(table).each_value { |rows| import_product(rows, result) }
  end

  # 商品・特性・企画・仕入先のコードを一括で引いておく
  # （グループ・行ごとの検索を避ける）
  def preload_references(table)
    @products_by_code = Product.includes(product_variants: :product_registry)
                               .where(code: column_values(table, "product_code"))
                               .index_by(&:code)
    @variants_by_sales_code = variants_by(table, "sales_code", :sales_code)
    @variants_by_sku = variants_by(table, "sku", :sku)
    @plans_by_code = ProductPlan.where(code: column_values(table, "product_plan_code"))
                                .index_by(&:code)
    @artists_by_code = Artist.where(code: column_values(table, "artist_code")).index_by(&:code)
    @venues_by_code = Venue.where(code: column_values(table, "venue_code")).index_by(&:code)
    @sales_units_by_plan_code = SalesUnit.includes(:tour).all.index_by(&:product_plan_code)
    @suppliers_by_code = Supplier.where(code: column_values(table, "default_supplier_code"))
                                 .index_by(&:code)
  end

  def variants_by(table, header, attribute)
    ProductVariant.includes(:product, :product_registry)
                  .where(attribute => column_values(table, header))
                  .index_by(&attribute)
  end

  # 1商品分（同じ商品コードの行）を取り込む
  def import_product(rows, result)
    first_row, first_line = rows.first
    header, header_error = @row_parser.product_header(first_row)
    return skip_group(result, rows.size, first_line, header_error) if header_error

    plan_attributes, plan_error = @row_parser.plan_attributes(first_row)
    return skip_group(result, rows.size, first_line, plan_error) if plan_error

    code = header[:code]
    parsed_rows = rows.filter_map do |row, line|
      parsed, error = @row_parser.variant_row(row, code)
      next row_error(result, line, error) if error

      parsed
    end
    return if parsed_rows.empty?

    save_product(code, header[:name], header[:venue], plan_attributes, parsed_rows, result, first_line)
  end

  # 商品・企画・特性・戸籍を同一トランザクションで保存する。
  # 検証に失敗したらグループごと巻き戻してスキップ記録する。
  def save_product(code, name, venue, plan_attributes, parsed_rows, result, first_line)
    product = @products_by_code[code] || Product.new(code: code)
    Product.transaction do
      plan = save_plan(plan_attributes)
      product.assign_attributes(name: name, product_plan: plan, venue: venue)
      variants = parsed_rows.map { |parsed| apply_variant(product, parsed) }
      product.save!
      # 既存特性はコード解決で引いた別オブジェクトのため、商品の保存だけでは
      # 特性・戸籍の変更が保存されない。明示的に保存する（同一トランザクション）
      variants.each(&:save!)
    end
    remember_saved(product)
    result.imported += 1
  rescue ActiveRecord::RecordInvalid => e
    result.skipped += parsed_rows.size
    result.errors << { line: first_line, reason: e.record.errors.full_messages.join("、") }
  end

  def save_plan(attributes)
    return nil if attributes.nil?

    plan = @plans_by_code[attributes[:code]] || ProductPlan.new(code: attributes[:code])
    plan.assign_attributes(attributes.except(:code))
    plan.save!
    @plans_by_code[plan.code] = plan
    plan
  end

  def apply_variant(product, parsed)
    variant = parsed[:existing] || product.product_variants.build
    variant.product = product
    variant.assign_attributes(parsed[:variant])
    registry = variant.product_registry || variant.build_product_registry
    registry.assign_attributes(parsed[:registry])
    variant
  end

  # 保存済みの商品・特性をコード解決の表へ反映する
  # （同じファイルの後続グループが新しいコードを引けるように。
  # コード解決の表は行パーサーと共有しているため、ここへの反映で足りる）
  def remember_saved(product)
    @products_by_code[product.code] = product
    product.product_variants.each do |variant|
      @variants_by_sales_code[variant.sales_code] = variant
      @variants_by_sku[variant.sku] = variant
    end
  end

  def row_error(result, line, reason)
    result.skipped += 1
    result.errors << { line: line, reason: reason }
    nil
  end
end
