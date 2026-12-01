# frozen_string_literal: true

require "csv"

# 入庫予定CSVの一括取り込み。
# 同じ入庫予定番号の行は1つの入庫予定（ヘッダー）にまとめ、各行が明細になる。
# ヘッダー項目（仕入先・倉庫・入庫予定日）はグループの先頭行の値を使う。
# 仕入先・倉庫・商品はコードで解決し、明細は画面登録と同じ
# InboundSchedule.normalize_lines で合算してから組み立てる。
class InboundCsvImporter
  HEADERS = %w[
    schedule_number supplier_code warehouse_code scheduled_date product_code quantity
  ].freeze

  Result = Struct.new(:imported, :skipped, :errors, keyword_init: true)

  # データ行数（ヘッダー行を除く）。バッチの総件数表示用
  def self.data_row_count(content)
    [ content.lines.count - 1, 0 ].max
  end

  def self.template_csv
    CSV.generate do |csv|
      csv << HEADERS
      csv << [ "INB-2026-001", "SUP-001", "MAIN", "2026-12-20", "SKU-001", 10 ]
      csv << [ "INB-2026-001", "SUP-001", "MAIN", "2026-12-20", "SKU-002", 5 ]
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

  # 入庫予定番号ごとに [row, 行番号] をまとめる
  def group_rows(table)
    groups = {}
    table.each.with_index(2) do |row, line|
      key = row["schedule_number"].to_s.strip
      (groups[key] ||= []) << [ row, line ]
    end
    groups
  end

  def import_group(rows, result)
    first_row, first_line = rows.first

    if InboundSchedule.exists?(schedule_number: first_row["schedule_number"].to_s.strip)
      skip_duplicate_group(rows, result)
      return
    end

    lines = InboundSchedule.normalize_lines(collect_lines(rows, result))
    return if lines.empty?

    supplier = Supplier.find_by(code: first_row["supplier_code"].to_s.strip)
    warehouse = Warehouse.find_by(code: first_row["warehouse_code"].to_s.strip)
    if supplier.nil? || warehouse.nil?
      result.skipped += lines.size
      result.errors << { line: first_line, reason: missing_master_reason(first_row, supplier, warehouse) }
      return
    end

    schedule = build_schedule(first_row, supplier, warehouse, lines)
    if schedule.save
      result.imported += 1
    else
      result.skipped += lines.size
      result.errors << { line: first_line, reason: schedule.errors.full_messages.join("、") }
    end
  end

  # 既に存在する入庫予定番号のグループは、全行を重複としてスキップ記録する
  def skip_duplicate_group(rows, result)
    first_row = rows.first.first
    rows.each do |_row, line|
      result.skipped += 1
      result.errors << { line: line, reason: "入庫予定番号が重複しています: #{first_row['schedule_number']}" }
    end
  end

  # 先頭行の仕入先コード・倉庫コードが解決できない場合の理由
  def missing_master_reason(row, supplier, warehouse)
    reasons = []
    reasons << "仕入先コードが存在しません: #{row['supplier_code']}" if supplier.nil?
    reasons << "倉庫コードが存在しません: #{row['warehouse_code']}" if warehouse.nil?
    reasons.join("、")
  end

  # 行ごとに商品と個数を検証し、[{ product_id:, quantity: }, ...] を返す。
  # 同じ商品の合算は InboundSchedule.normalize_lines に委ねる（画面登録と同じ経路）。
  # 検証に失敗した行はスキップとして記録する。
  def collect_lines(rows, result)
    lines = []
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
      lines << { product_id: product.id, quantity: quantity }
    end
    lines
  end

  # ヘッダー項目はグループの先頭行から、明細は合算済みの行から組み立てる
  def build_schedule(first_row, supplier, warehouse, lines)
    schedule = InboundSchedule.new(
      schedule_number: first_row["schedule_number"].to_s.strip,
      supplier: supplier,
      warehouse: warehouse,
      scheduled_date: first_row["scheduled_date"].to_s.strip
    )
    schedule.build_lines(lines)
    schedule
  end
end
