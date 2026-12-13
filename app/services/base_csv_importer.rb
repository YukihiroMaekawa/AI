# frozen_string_literal: true

require "csv"

# CSV一括取り込みの共通骨格。
# 「同じ番号の行を1つのヘッダー（注文・入庫予定）にまとめ、各行が明細になる」
# 取り込みの流れをここに寄せる:
# - 文字コードを UTF-8 にそろえ、BOM を取り除いてパースする
# - 必須ヘッダーの不足を検証する
# - 番号（GROUP_KEY 列）でグループ化し、既存番号のグループは重複として全行スキップする
# - 行ごとに商品コードと個数を検証する（validated_rows）
# - グループごとにレコードを組み立てて保存し、成功・スキップ件数を集計する
#
# サブクラスは差分だけを実装する:
# - 定数 HEADERS / GROUP_KEY / TEMPLATE_ROWS / FORBIDDEN_HEADERS（任意）
# - duplicate_record? / duplicate_reason（重複の判定と文言）
# - collect_lines（検証済み行のまとめ方。明細合算の経路は対象ごとに意味が
#   異なるため共通化しない: 注文はインポーター内で合算し、入庫予定は
#   InboundSchedule.normalize_lines に委ねる）
# - build_record（ヘッダーの組み立て。グループ単位でスキップする場合は
#   理由を result に記録して nil を返す）
class BaseCsvImporter
  Result = Struct.new(:imported, :skipped, :errors, keyword_init: true)

  # 廃止した列。CSVに含まれていたらフォーマットエラーとして取り込まない
  # （サブクラスが必要に応じて上書きする）
  FORBIDDEN_HEADERS = [].freeze

  # データ行数（ヘッダー行を除く）。バッチの総件数表示用
  def self.data_row_count(content)
    [ content.lines.count - 1, 0 ].max
  end

  def self.template_csv
    CSV.generate do |csv|
      csv << self::HEADERS
      self::TEMPLATE_ROWS.each { |row| csv << row }
    end
  end

  def import(content)
    result = Result.new(imported: 0, skipped: 0, errors: [])
    table = parse_table(content)
    return result unless validate_headers(table, result)

    group_rows(table).each_value { |rows| import_group(rows, result) }
    result
  rescue CSV::MalformedCSVError, ArgumentError => e
    result ||= Result.new(imported: 0, skipped: 0, errors: [])
    result.errors << { line: 0, reason: "CSVを読み取れませんでした: #{e.message}" }
    result
  end

  private

  # ヘッダーの不足・使用できない列を検証する（不正なら result に記録して false）
  def validate_headers(table, result)
    headers = (table.headers || []).compact

    missing = self.class::HEADERS - headers
    unless missing.empty?
      result.errors << { line: 1, reason: "ヘッダーが不足しています: #{missing.join(', ')}" }
      return false
    end

    forbidden = self.class::FORBIDDEN_HEADERS & headers
    unless forbidden.empty?
      result.errors << { line: 1, reason: "使用できない列が含まれています: #{forbidden.join(', ')}" }
      return false
    end

    true
  end

  # 文字コードを UTF-8 にそろえ、BOM を取り除いてからパースする
  def parse_table(content)
    text = content.to_s.dup.force_encoding(Encoding::UTF_8).scrub.sub("\uFEFF", "")
    CSV.parse(text, headers: true)
  end

  # 番号ごとに [row, 行番号] をまとめる
  def group_rows(table)
    groups = {}
    table.each.with_index(2) do |row, line|
      key = row[self.class::GROUP_KEY].to_s.strip
      (groups[key] ||= []) << [ row, line ]
    end
    groups
  end

  def import_group(rows, result)
    first_row, first_line = rows.first

    if duplicate_record?(first_row)
      skip_duplicate_group(rows, result)
      return
    end

    collected = collect_lines(rows, result)
    return if collected.empty?

    record = build_record(first_row, collected, result, first_line)
    return if record.nil?

    if record.save
      result.imported += 1
    else
      result.skipped += collected.size
      result.errors << { line: first_line, reason: record.errors.full_messages.join("、") }
    end
  end

  # 既に存在する番号のグループは、全行を重複としてスキップ記録する
  def skip_duplicate_group(rows, result)
    first_row = rows.first.first
    rows.each do |_row, line|
      result.skipped += 1
      result.errors << { line: line, reason: duplicate_reason(first_row) }
    end
  end

  # 行ごとに商品と個数を検証し、[product, quantity] の配列を返す。
  # 検証に失敗した行はスキップとして記録する。
  def validated_rows(rows, result)
    pairs = []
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
      pairs << [ product, quantity ]
    end
    pairs
  end

  # --- 以下はサブクラスが実装する差分 ---

  # 先頭行の番号に対応するレコードが既に存在するか
  def duplicate_record?(_first_row)
    raise NotImplementedError, "#{self.class} は duplicate_record? を実装してください"
  end

  # 重複グループのスキップ理由
  def duplicate_reason(_first_row)
    raise NotImplementedError, "#{self.class} は duplicate_reason を実装してください"
  end

  # 検証済み行を対象ごとの明細表現にまとめる（空ならグループをスキップ）
  def collect_lines(_rows, _result)
    raise NotImplementedError, "#{self.class} は collect_lines を実装してください"
  end

  # ヘッダーレコードを組み立てる（保存はしない）。
  # グループ単位でスキップする場合は理由を result に記録して nil を返す
  def build_record(_first_row, _collected, _result, _first_line)
    raise NotImplementedError, "#{self.class} は build_record を実装してください"
  end
end
