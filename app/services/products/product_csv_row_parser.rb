# frozen_string_literal: true

# 商品CSVの行解析。CSVの行を商品企画・商品特性・商品戸籍の属性ハッシュへ
# 組み立て、検証に失敗したら理由を返す。保存と件数集計は
# Products::ProductCsvImporter が担い、ここは行→属性の変換だけを持つ。
# コード解決の表（企画・仕入先・既存特性）はインポーターが事前に
# 一括で引いたものを受け取る（行ごとの検索を避ける）。
# 単位の正は画面・APIと同じ: 特性の一致判定は販売用商品CDまたはSKU。
class Products::ProductCsvRowParser
  include CsvValueParsing

  # 取扱フラグ列と表示名（真偽値の解釈とエラー文言の正）
  BOOLEAN_FIELDS = {
    "mail_delivery" => "メール便対応",
    "cool_delivery" => "クール便",
    "hazardous" => "危険物",
    "fragile" => "割れ物",
    "coupon" => "クーポン対象",
    "subscription_delivery" => "定期配送可否",
    "artist_ticket" => "アーティストチケット"
  }.freeze

  def initialize(plans_by_code:, suppliers_by_code:, variants_by_sales_code:, variants_by_sku:,
                 artists_by_code: {}, venues_by_code: {}, sales_units_by_plan_code: {})
    @plans_by_code = plans_by_code
    @suppliers_by_code = suppliers_by_code
    @variants_by_sales_code = variants_by_sales_code
    @variants_by_sku = variants_by_sku
    @artists_by_code = artists_by_code
    @venues_by_code = venues_by_code
    @sales_units_by_plan_code = sales_units_by_plan_code
    @seen_sales_codes = {}
    @seen_skus = {}
  end

  # 商品グループの先頭行から商品コード・商品名を組み立てる
  def product_header(row)
    code = row["product_code"].to_s.strip
    return [ nil, "商品コードが未入力です" ] if code.empty?

    name = row["product_name"].to_s.strip
    return [ nil, "商品名が未入力です" ] if name.empty?

    venue_code = row["venue_code"].to_s.strip
    venue = @venues_by_code[venue_code] if venue_code.present?
    return [ nil, "会場コードが存在しません: #{venue_code}" ] if venue_code.present? && venue.nil?

    [ { code: code, name: name, venue: venue }, nil ]
  end

  # 商品企画の属性を先頭行から組み立てる。戻り値は [属性ハッシュ, エラー理由]。
  # 企画コード空欄は企画なし（属性 nil）。企画名は既存企画では空欄なら現行値を
  # 保ち、新規企画では必須。販売期間は空欄を未設定としてそのまま反映する。
  def plan_attributes(row)
    code = row["product_plan_code"].to_s.strip
    name = row["product_plan_name"].to_s.strip
    start_on, start_error = parse_date(row["sales_start_on"], "販売開始日")
    return [ nil, start_error ] if start_error

    end_on, end_error = parse_date(row["sales_end_on"], "販売終了日")
    return [ nil, end_error ] if end_error
    artist_code = row["artist_code"].to_s.strip
    sales_type = row["sales_type"].to_s.strip
    issuance_method = row["ticket_issuance_method"].to_s.strip
    return plan_without_code(name, artist_code, sales_type, issuance_method, start_on, end_on) if code.empty?

    existing = @plans_by_code[code]
    plan_name = name.presence || existing&.name
    return [ nil, "商品企画名が未入力です: #{code}" ] if plan_name.blank?
    if start_on && end_on && end_on < start_on
      return [ nil, "販売終了日は販売開始日以降の日付を指定してください" ]
    end
    sales_type = sales_type.presence || existing&.sales_type || "standard"
    return [ nil, "商品企画の販売区分が不正です: #{sales_type}" ] unless ProductPlan::SALES_TYPES.key?(sales_type)
    sales_unit = existing&.sales_unit
    sales_unit ||= @sales_units_by_plan_code[code] if sales_type == "ticket"
    if sales_type == "ticket" && sales_unit.nil?
      return [ nil, "チケット販売の商品企画には販売単位が必要です: #{code}" ]
    end
    if sales_type != "ticket" && sales_unit
      return [ nil, "通常販売の商品企画に販売単位は設定できません" ]
    end
    if sales_unit && sales_unit.product_plan_code != code
      return [ nil, "商品企画コードが販売単位と一致しません: #{code}" ]
    end
    issuance_method = issuance_method.presence || (sales_type == "ticket" ? existing&.ticket_issuance_method : nil)
    if sales_type == "ticket" && !ProductPlan::TICKET_ISSUANCE_METHODS.key?(issuance_method)
      return [ nil, "発券方式が不正です: #{issuance_method}" ]
    end
    if sales_type != "ticket" && issuance_method.present?
      return [ nil, "通常販売の商品企画に発券方式は設定できません" ]
    end

    artist = @artists_by_code[artist_code] if artist_code.present?
    artist ||= existing&.artist if artist_code.blank?
    return [ nil, "アーティストコードが存在しません: #{artist_code}" ] if artist_code.present? && artist.nil?
    return [ nil, "チケット販売の商品企画にはアーティストが必要です" ] if sales_type == "ticket" && artist.nil?

    [ { code: code, name: plan_name, artist: artist, sales_unit: sales_unit,
        sales_type: sales_type,
        ticket_issuance_method: issuance_method.presence,
        sales_start_on: start_on, sales_end_on: end_on }, nil ]
  end

  # 特性1行を検証して属性ハッシュにする。
  # 戻り値は [{ existing:, variant:, registry: }, nil] か [nil, エラー理由]。
  def variant_row(row, product_code)
    sales_code = row["sales_code"].to_s.strip
    return [ nil, "販売用商品CDが未入力です" ] if sales_code.empty?

    sku = row["sku"].to_s.strip
    return [ nil, "SKUが未入力です" ] if sku.empty?
    return [ nil, "販売用商品CDがファイル内で重複しています: #{sales_code}" ] if @seen_sales_codes.key?(sales_code)
    return [ nil, "SKUがファイル内で重複しています: #{sku}" ] if @seen_skus.key?(sku)

    variant_attributes, error = variant_attributes_for(row, sales_code, sku)
    return [ nil, error ] if error

    registry_attributes, error = registry_attributes_for(row)
    return [ nil, error ] if error
    ticket_plan, issuance_method = ticket_plan_for(row)
    if registry_attributes[:artist_ticket] && !ticket_plan
      return [ nil, "アーティストチケットにはチケット販売の商品企画が必要です" ]
    end
    if (registry_attributes[:artist_ticket] || ticket_plan) && variant_attributes[:ticket_type].blank?
      return [ nil, "チケット商品にはチケット種別が必要です" ]
    end
    if !registry_attributes[:artist_ticket] && variant_attributes[:ticket_type].present? && !ticket_plan
      return [ nil, "通常商品にチケット種別は設定できません" ]
    end
    if ticket_plan && registry_attributes[:artist_ticket] != (issuance_method != "paper")
      return [ nil, "発券方式に合った在庫管理設定を指定してください" ]
    end

    existing, error = resolve_existing_variant(sales_code, sku, product_code)
    return [ nil, error ] if error

    @seen_sales_codes[sales_code] = product_code
    @seen_skus[sku] = product_code
    [ { existing: existing, variant: variant_attributes, registry: registry_attributes }, nil ]
  end

  private

  # 企画コード空欄の行。企画名・販売期間だけ入っているのは取り違えとして弾く
  def plan_without_code(name, artist_code, sales_type, issuance_method, start_on, end_on)
    return [ nil, "商品企画コードが未入力です" ] if name.present? || start_on || end_on
    return [ nil, "商品企画コードが未入力です" ] if artist_code.present? || issuance_method.present?
    return [ nil, "商品企画コードが未入力です" ] if sales_type.present? && sales_type != "standard"

    [ nil, nil ]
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
        ticket_type: row["ticket_type"].to_s.strip.presence,
        price: price, tax_rate: tax_rate }, nil ]
  end

  def ticket_plan_for(row)
    plan = @plans_by_code[row["product_plan_code"].to_s.strip]
    sales_type = row["sales_type"].to_s.strip.presence || plan&.sales_type
    issuance_method = row["ticket_issuance_method"].to_s.strip.presence ||
                      plan&.ticket_issuance_method
    [ sales_type == "ticket", issuance_method ]
  end

  # 商品戸籍の項目（容積率・在庫下限数・既定仕入先は空欄で未設定）
  def registry_attributes_for(row)
    flags, error = boolean_attributes_for(row)
    return [ nil, error ] if error
    return [ flags.merge(category: nil, weight_grams: nil, packing_type: nil,
                         packaging_size: nil, volume_rate: nil, low_stock_threshold: nil,
                         default_supplier: nil), nil ] if flags[:artist_ticket]

    category = row["category"].to_s.strip
    return [ nil, "カテゴリが未入力です" ] if category.empty?

    weight, error = parse_integer(row["weight_grams"], "重量（g）", required: true, range: 1..)
    return [ nil, error ] if error

    packing_type = row["packing_type"].to_s.strip
    return [ nil, "梱包区分が未入力です" ] if packing_type.empty?
    unless ProductRegistry::PACKING_TYPES.key?(packing_type)
      return [ nil, "梱包区分が不正です: #{packing_type}" ]
    end

    return [ nil, "メール便対応とクール便は同時に設定できません" ] if flags[:mail_delivery] && flags[:cool_delivery]

    volume_rate, error = parse_integer(row["volume_rate"], "容積率",
                                       range: 1..Shipping::BoxCapacity::CAPACITY)
    return [ nil, error ] if error

    low_stock_threshold, error = parse_integer(row["low_stock_threshold"], "在庫下限数", range: 0..)
    return [ nil, error ] if error

    supplier, error = resolve_supplier(row)
    return [ nil, error ] if error

    packaging_size, error = parse_integer(row["packaging_size"], "梱包サイズ", required: true)
    return [ nil, error ] if error
    unless ProductRegistry::PACKAGING_SIZES.include?(packaging_size)
      return [ nil, "梱包サイズが不正です: #{row['packaging_size']}" ]
    end

    [ flags.merge(category: category, weight_grams: weight, packing_type: packing_type,
                  packaging_size: packaging_size, volume_rate: volume_rate,
                  low_stock_threshold: low_stock_threshold,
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

  def resolve_supplier(row)
    code = row["default_supplier_code"].to_s.strip
    return [ nil, nil ] if code.empty?

    supplier = @suppliers_by_code[code]
    return [ supplier, nil ] if supplier

    [ nil, "既定仕入先コードが存在しません: #{code}" ]
  end
end
