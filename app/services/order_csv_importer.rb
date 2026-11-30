# frozen_string_literal: true

require "csv"

# 注文CSVの一括取り込み。
# 同じ注文番号の行は1つの注文（ヘッダー）にまとめ、各行が注文明細になる。
# ヘッダー項目（お届け先・配送予定日など）はグループの先頭行の値を使う。
class OrderCsvImporter
  HEADERS = %w[
    order_number product_code quantity recipient_name
    recipient_address recipient_phone delivery_date status
  ].freeze

  Result = Struct.new(:imported, :skipped, :errors, keyword_init: true)

  # データ行数（ヘッダー行を除く）。バッチの総件数表示用
  def self.data_row_count(content)
    [ content.lines.count - 1, 0 ].max
  end

  def self.template_csv
    CSV.generate do |csv|
      csv << HEADERS
      csv << [ "ORD-2026-001", "SKU-001", 3, "山田太郎", "東京都千代田区1-1-1", "090-0000-0000", "2026-12-01", "pending" ]
      csv << [ "ORD-2026-001", "SKU-002", 2, "山田太郎", "東京都千代田区1-1-1", "090-0000-0000", "2026-12-01", "pending" ]
    end
  end

  def import(content)
    result = Result.new(imported: 0, skipped: 0, errors: [])
    table = parse_table(content)

    missing = HEADERS - (table.headers || []).compact
    unless missing.empty?
      result.errors << { line: 1, reason: "ヘッダーが不足しています: #{missing.join(', ')}" }
      return result
    end

    group_rows(table).each_value { |rows| import_group(rows, result) }
    result
  rescue CSV::MalformedCSVError, ArgumentError => e
    result ||= Result.new(imported: 0, skipped: 0, errors: [])
    result.errors << { line: 0, reason: "CSVを読み取れませんでした: #{e.message}" }
    result
  end

  private

  # 文字コードを UTF-8 にそろえ、BOM を取り除いてからパースする
  def parse_table(content)
    text = content.to_s.dup.force_encoding(Encoding::UTF_8).scrub.sub("\uFEFF", "")
    CSV.parse(text, headers: true)
  end

  # 注文番号ごとに [row, 行番号] をまとめる
  def group_rows(table)
    groups = {}
    table.each.with_index(2) do |row, line|
      key = row["order_number"].to_s.strip
      (groups[key] ||= []) << [ row, line ]
    end
    groups
  end

  def import_group(rows, result)
    first_row, first_line = rows.first

    if Order.exists?(order_number: first_row["order_number"].to_s.strip)
      skip_duplicate_group(rows, result)
      return
    end

    quantities = collect_quantities(rows, result)
    return if quantities.empty?

    order = build_order(first_row, quantities)
    if order.save
      result.imported += 1
    else
      result.skipped += quantities.size
      result.errors << { line: first_line, reason: order.errors.full_messages.join("、") }
    end
  end

  # 既に存在する注文番号のグループは、全行を重複としてスキップ記録する
  def skip_duplicate_group(rows, result)
    first_row = rows.first.first
    rows.each do |_row, line|
      result.skipped += 1
      result.errors << { line: line, reason: "注文番号が重複しています: #{first_row['order_number']}" }
    end
  end

  # 行ごとに商品と個数を検証し、product => 合計個数 を返す（同じ商品の行は合算）。
  # 検証に失敗した行はスキップとして記録する。
  def collect_quantities(rows, result)
    quantities = {}
    rows.each do |row, line|
      product = Product.find_by(code: row["product_code"].to_s.strip)
      if product.nil?
        result.skipped += 1
        result.errors << { line: line, reason: "商品コードが存在しません: #{row['product_code']}" }
        next
      end
      quantity = Integer(row["quantity"].to_s.strip, exception: false)
      if quantity.nil? || quantity <= 0
        result.skipped += 1
        result.errors << { line: line, reason: "個数が不正です: #{row['quantity']}" }
        next
      end
      quantities[product] = (quantities[product] || 0) + quantity
    end
    quantities
  end

  # ヘッダー項目はグループの先頭行から、明細は集計済みの数量から組み立てる
  def build_order(first_row, quantities)
    order = Order.new(
      order_number: first_row["order_number"].to_s.strip,
      recipient_name: first_row["recipient_name"].to_s.strip,
      recipient_address: first_row["recipient_address"].to_s.strip,
      recipient_phone: first_row["recipient_phone"].to_s.strip,
      delivery_date: first_row["delivery_date"].to_s.strip,
      status: first_row["status"].to_s.strip.presence || "pending"
    )
    quantities.each do |product, quantity|
      order.order_lines.build(product: product, quantity: quantity)
    end
    order
  end
end
