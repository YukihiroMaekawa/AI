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
class Products::ProductCsvImporter < BaseCsvImporter
  HEADERS = %w[
    product_code product_name product_plan_code product_plan_name
    sales_start_on sales_end_on sales_code sku color size price tax_rate
    category weight_grams packing_type mail_delivery cool_delivery
    hazardous fragile volume_rate low_stock_threshold default_supplier_code
    coupon
  ].freeze

  # グループ化のキーになる商品コード列
  GROUP_KEY = "product_code"

  TEMPLATE_ROWS = [
    [ "0001", "洋服", "2026-SPRING", "2026春物", "2026-03-01", "2026-05-31",
      "0001-1", "1111", "白", "100", 1500, 10,
      "衣類", 300, "small", false, false, false, false, 20, 5, "SUP-001", false ],
    [ "0001", "洋服", "2026-SPRING", "2026春物", "2026-03-01", "2026-05-31",
      "0001-2", "2222", "白", "110", 1600, 10,
      "衣類", 330, "small", false, false, false, false, 20, 5, "SUP-001", false ]
  ].freeze

  # 取扱フラグ列と表示名（真偽値の解釈とエラー文言の正）
  BOOLEAN_FIELDS = {
    "mail_delivery" => "メール便対応",
    "cool_delivery" => "クール便",
    "hazardous" => "危険物",
    "fragile" => "割れ物",
    "coupon" => "クーポン対象"
  }.freeze
  TRUE_VALUES = %w[true 1].freeze
  FALSE_VALUES = %w[false 0].freeze

  private

  # 商品CSVは既存更新があるため、注文・入庫予定の「重複スキップ」骨格ではなく
  # グループごとに登録・更新する（上限・ヘッダー検証は基底クラスが担う）
  def import_table(table, result)
    preload_references(table)
    @seen_sales_codes = {}
    @seen_skus = {}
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
    code = first_row["product_code"].to_s.strip
    return skip_group(rows, result, first_line, "商品コードが未入力です") if code.empty?

    name = first_row["product_name"].to_s.strip
    return skip_group(rows, result, first_line, "商品名が未入力です") if name.empty?

    plan_attributes, plan_error = plan_attributes_for(first_row)
    return skip_group(rows, result, first_line, plan_error) if plan_error

    parsed_rows = rows.filter_map { |row, line| parse_variant_row(row, line, result, code) }
    return if parsed_rows.empty?

    save_product(code, name, plan_attributes, parsed_rows, result, first_line)
  end

  # 商品企画の属性を先頭行から組み立てる。戻り値は [属性ハッシュ, エラー理由]。
  # 企画コード空欄は企画なし（属性 nil）。企画名は既存企画では空欄なら現行値を
  # 保ち、新規企画では必須。販売期間は空欄を未設定としてそのまま反映する。
  def plan_attributes_for(row)
    code = row["product_plan_code"].to_s.strip
    name = row["product_plan_name"].to_s.strip
    start_on, start_error = parse_date(row["sales_start_on"], "販売開始日")
    return [ nil, start_error ] if start_error

    end_on, end_error = parse_date(row["sales_end_on"], "販売終了日")
    return [ nil, end_error ] if end_error

    if code.empty?
      return [ nil, "商品企画コードが未入力です" ] if name.present? || start_on || end_on

      return [ nil, nil ]
    end

    existing = @plans_by_code[code]
    plan_name = name.presence || existing&.name
    return [ nil, "商品企画名が未入力です: #{code}" ] if plan_name.blank?
    if start_on && end_on && end_on < start_on
      return [ nil, "販売終了日は販売開始日以降の日付を指定してください" ]
    end

    [ { code: code, name: plan_name, sales_start_on: start_on, sales_end_on: end_on }, nil ]
  end

  def parse_date(value, label)
    text = value.to_s.strip
    return [ nil, nil ] if text.empty?

    [ Date.iso8601(text), nil ]
  rescue Date::Error
    [ nil, "#{label}が不正です: #{text}" ]
  end

  # 特性1行を検証して属性ハッシュにする。不正な行はスキップ記録して nil。
  def parse_variant_row(row, line, result, product_code)
    sales_code = row["sales_code"].to_s.strip
    return row_error(result, line, "販売用商品CDが未入力です") if sales_code.empty?

    sku = row["sku"].to_s.strip
    return row_error(result, line, "SKUが未入力です") if sku.empty?
    return row_error(result, line, "販売用商品CDがファイル内で重複しています: #{sales_code}") if @seen_sales_codes.key?(sales_code)
    return row_error(result, line, "SKUがファイル内で重複しています: #{sku}") if @seen_skus.key?(sku)

    variant_attributes, error = variant_attributes_for(row, sales_code, sku)
    return row_error(result, line, error) if error

    registry_attributes, error = registry_attributes_for(row)
    return row_error(result, line, error) if error

    existing, error = resolve_existing_variant(sales_code, sku, product_code)
    return row_error(result, line, error) if error

    @seen_sales_codes[sales_code] = product_code
    @seen_skus[sku] = product_code
    { existing: existing, variant: variant_attributes, registry: registry_attributes }
  end

  # 販売用商品CDまたはSKUで既存特性を引く（商品APIと同じ一致判定）。
  # 別の商品の特性・別々の特性を指す場合は取り違えとして行をスキップする。
  def resolve_existing_variant(sales_code, sku, product_code)
    by_sales_code = @variants_by_sales_code[sales_code]
    by_sku = @variants_by_sku[sku]
    if by_sales_code && by_sku && by_sales_code.id != by_sku.id
      return [ nil, "販売用商品CDとSKUが別の商品特性を指しています: #{sales_code} / #{sku}" ]
    end

    existing = by_sales_code || by_sku
    return [ nil, nil ] if existing.nil?
    return [ existing, nil ] if existing.product.code == product_code

    [ nil, "販売用商品CDまたはSKUが別の商品に登録されています: #{sales_code} / #{sku}" ]
  end

  # 商品特性自身の項目（色・サイズ・販売金額は空欄で未設定）
  def variant_attributes_for(row, sales_code, sku)
    price, error = parse_integer(row["price"], "販売金額", range: 0..)
    return [ nil, error ] if error

    tax_rate, error = parse_integer(row["tax_rate"], "消費税率", required: true)
    return [ nil, error ] if error
    return [ nil, "消費税率が不正です: #{row['tax_rate']}" ] unless TaxCalculator::RATES.include?(tax_rate)

    [ { sales_code: sales_code, sku: sku,
        color: row["color"].to_s.strip.presence, size: row["size"].to_s.strip.presence,
        price: price, tax_rate: tax_rate }, nil ]
  end

  # 商品戸籍の項目（容積率・在庫下限数・既定仕入先は空欄で未設定）
  def registry_attributes_for(row)
    category = row["category"].to_s.strip
    return [ nil, "カテゴリが未入力です" ] if category.empty?

    weight, error = parse_integer(row["weight_grams"], "重量（g）", required: true, range: 1..)
    return [ nil, error ] if error

    packing_type = row["packing_type"].to_s.strip
    return [ nil, "梱包区分が未入力です" ] if packing_type.empty?
    unless ProductRegistry::PACKING_TYPES.key?(packing_type)
      return [ nil, "梱包区分が不正です: #{packing_type}" ]
    end

    flags, error = boolean_attributes_for(row)
    return [ nil, error ] if error
    return [ nil, "メール便対応とクール便は同時に設定できません" ] if flags[:mail_delivery] && flags[:cool_delivery]

    volume_rate, error = parse_integer(row["volume_rate"], "容積率",
                                       range: 1..Shipping::BoxCapacity::CAPACITY)
    return [ nil, error ] if error

    low_stock_threshold, error = parse_integer(row["low_stock_threshold"], "在庫下限数", range: 0..)
    return [ nil, error ] if error

    supplier, error = resolve_supplier(row)
    return [ nil, error ] if error

    [ flags.merge(category: category, weight_grams: weight, packing_type: packing_type,
                  volume_rate: volume_rate, low_stock_threshold: low_stock_threshold,
                  default_supplier: supplier), nil ]
  end

  def boolean_attributes_for(row)
    attributes = {}
    BOOLEAN_FIELDS.each do |field, label|
      value, error = parse_boolean(row[field], label)
      return [ nil, error ] if error

      attributes[field.to_sym] = value
    end
    [ attributes, nil ]
  end

  # 真偽値列は true/false・1/0 を受け付け、空欄は false とする
  def parse_boolean(value, label)
    text = value.to_s.strip.downcase
    return [ false, nil ] if text.empty? || FALSE_VALUES.include?(text)
    return [ true, nil ] if TRUE_VALUES.include?(text)

    [ nil, "#{label}が不正です: #{value}" ]
  end

  def resolve_supplier(row)
    code = row["default_supplier_code"].to_s.strip
    return [ nil, nil ] if code.empty?

    supplier = @suppliers_by_code[code]
    return [ supplier, nil ] if supplier

    [ nil, "既定仕入先コードが存在しません: #{code}" ]
  end

  # 整数列を解釈する。空欄は任意項目なら nil、必須項目ならエラー。
  def parse_integer(value, label, required: false, range: nil)
    text = value.to_s.strip
    return [ nil, "#{label}が未入力です" ] if text.empty? && required
    return [ nil, nil ] if text.empty?

    number = Integer(text, exception: false)
    return [ nil, "#{label}が不正です: #{text}" ] if number.nil?
    return [ nil, "#{label}が不正です: #{text}" ] if range && !range.cover?(number)

    [ number, nil ]
  end

  # 商品・企画・特性・戸籍を同一トランザクションで保存する。
  # 検証に失敗したらグループごと巻き戻してスキップ記録する。
  def save_product(code, name, plan_attributes, parsed_rows, result, first_line)
    product = @products_by_code[code] || Product.new(code: code)
    Product.transaction do
      plan = save_plan(plan_attributes)
      product.assign_attributes(name: name, product_plan: plan)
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
  # （同じファイルの後続グループが新しいコードを引けるように）
  def remember_saved(product)
    @products_by_code[product.code] = product
    product.product_variants.each do |variant|
      @variants_by_sales_code[variant.sales_code] = variant
      @variants_by_sku[variant.sku] = variant
    end
  end

  def skip_group(rows, result, line, reason)
    result.skipped += rows.size
    result.errors << { line: line, reason: reason }
    nil
  end

  def row_error(result, line, reason)
    result.skipped += 1
    result.errors << { line: line, reason: reason }
    nil
  end
end
