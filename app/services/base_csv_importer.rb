# frozen_string_literal: true

require "csv"

# CSV一括取り込みの共通骨格。
# 「同じ番号の行を1つのヘッダー（注文・入庫予定）にまとめ、各行が明細になる」
# 取り込みの流れをここに寄せる:
# - ファイルサイズ・データ行数の上限を検証する（入口のコントローラでも
#   同じ上限で弾く。ここはジョブ経由でもすり抜けないための最終防衛）
# - 文字コードを UTF-8 にそろえ、BOM を取り除いてパースする
# - 必須ヘッダーの不足を検証する
# - 販売用商品CD・SKUなど、行・グループごとのコード解決は事前に一括で引いて
#   N+1 を避ける（preload_references）
# - 番号（GROUP_KEY 列）でグループ化し、既存番号のグループは重複として全行スキップする
# - 行ごとに商品特性コードと個数を検証する（validated_rows）
# - グループごとにレコードを組み立てて保存し、成功・スキップ件数を集計する
#
# サブクラスは差分だけを実装する:
# - 定数 HEADERS / GROUP_KEY / TEMPLATE_ROWS / FORBIDDEN_HEADERS（任意）
# - 既存レコードを更新する対象（商品CSV）は import_table を上書きし、
#   グループごとの登録・更新を自前で行う（上限・ヘッダー検証・
#   グループ化・テンプレートはここを共用する）
# - duplicate_record? / duplicate_reason（重複の判定と文言）
# - collect_lines（検証済み行のまとめ方。明細合算の経路は対象ごとに意味が
#   異なるため共通化しない: 注文はインポーター内で合算し、入庫予定は
#   InboundSchedule.normalize_lines に委ねる）
# - build_record（ヘッダーの組み立て。グループ単位でスキップする場合は
#   理由を result に記録して nil を返す）
class BaseCsvImporter
  # 整数・真偽値・日付の解釈（行パーサーと共用）
  include CsvValueParsing

  Result = Struct.new(:imported, :skipped, :errors, keyword_init: true)

  # 廃止した列。CSVに含まれていたらフォーマットエラーとして取り込まない
  # （サブクラスが必要に応じて上書きする）
  FORBIDDEN_HEADERS = [].freeze
  OPTIONAL_HEADERS = [].freeze

  # 取り込み上限。巨大ファイルでバッチ履歴（payload）やワーカーを
  # 圧迫しないための上限で、入口のコントローラと画面表示もこの定数を正とする
  MAX_FILE_BYTES = 5 * 1024 * 1024
  MAX_DATA_ROWS = 10_000

  # 列の表示文言（取り込み画面用）。列名は HEADERS が正で、
  # 画面側に列名を手書きしない
  def self.columns_text
    "CSVの列: #{self::HEADERS.join(', ')}"
  end

  # 上限の表示文言（画面・エラーで共用する）
  def self.limits_text
    "ファイルサイズは#{MAX_FILE_BYTES / (1024 * 1024)}MBまで、" \
      "データ行数は#{MAX_DATA_ROWS.to_fs(:delimited)}行までです"
  end

  # データ行数（ヘッダー行を除く）。上限検証と、実行時に書くバッチの対象件数用
  def self.data_row_count(content)
    [ content.lines.count - 1, 0 ].max
  end

  def self.template_csv
    CSV.generate do |csv|
      csv << self::HEADERS
      self::TEMPLATE_ROWS.each { |row| csv << row }
    end
  end

  # 入口はエクスポーター（BaseCsvExporter.call）とそろえて .call に統一する
  def self.call(content)
    new.call(content)
  end

  def call(content)
    result = Result.new(imported: 0, skipped: 0, errors: [])
    return result unless validate_size(content, result)

    table = parse_table(content)
    return result unless validate_headers(table, result)
    return result unless validate_row_count(table, result)

    import_table(table, result)
    result
  rescue CSV::MalformedCSVError, ArgumentError => e
    result ||= Result.new(imported: 0, skipped: 0, errors: [])
    result.errors << { line: 0, reason: "CSVを読み取れませんでした: #{e.message}" }
    result
  end

  private

  # 検証済みテーブルを取り込む。既定は「番号でグループ化し、既存番号は
  # 重複スキップ」する注文・入庫予定の骨格。既存更新のある対象は上書きする。
  def import_table(table, result)
    preload_product_variants(table)
    preload_references(table)
    group_rows(table).each_value { |rows| import_group(rows, result) }
  end

  # ファイルサイズの上限を検証する（超過なら result に記録して false）
  def validate_size(content, result)
    return true if content.to_s.bytesize <= MAX_FILE_BYTES

    result.errors << { line: 0, reason: "CSVファイルが大きすぎます（#{self.class.limits_text}）" }
    false
  end

  # データ行数の上限を検証する（超過なら result に記録して false）
  def validate_row_count(table, result)
    return true if table.size <= MAX_DATA_ROWS

    result.errors << { line: 0,
                       reason: "データ行数が多すぎます: #{table.size.to_fs(:delimited)}行" \
                               "（#{self.class.limits_text}）" }
    false
  end

  # 商品特性コード（注文は販売用商品CD、入庫はSKU）を一括で解決しておく
  def preload_product_variants(table)
    header = self.class::VARIANT_CODE_HEADER
    attribute = self.class::VARIANT_CODE_ATTRIBUTE
    @variants_by_code = ProductVariant.includes(:product, :product_registry)
                                      .where(attribute => column_values(table, header))
                                      .index_by(&attribute)
  end

  # 列の値を空白除去・重複除去して返す（一括解決の検索キー用）
  def column_values(table, name)
    table.map { |row| row[name].to_s.strip }.reject(&:empty?).uniq
  end

  # ヘッダーの不足・使用できない列を検証する（不正なら result に記録して false）
  def validate_headers(table, result)
    headers = (table.headers || []).compact

    missing = (self.class::HEADERS - self.class::OPTIONAL_HEADERS) - headers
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

    unless record.save
      result.skipped += collected.size
      result.errors << { line: first_line, reason: record.errors.full_messages.join("、") }
      return
    end

    result.imported += 1
  end

  # 既に存在する番号のグループは、全行を重複としてスキップ記録する
  def skip_duplicate_group(rows, result)
    first_row = rows.first.first
    rows.each do |_row, line|
      result.skipped += 1
      result.errors << { line: line, reason: duplicate_reason(first_row) }
    end
  end

  def skip_group(result, skipped_count, first_line, reason)
    result.skipped += skipped_count
    result.errors << { line: first_line, reason: reason }
    nil
  end

  # 行ごとに商品特性と個数を検証し、[product_variant, quantity] の配列を返す。
  # 検証に失敗した行はスキップとして記録する。
  def validated_rows(rows, result)
    pairs = []
    rows.each do |row, line|
      header = self.class::VARIANT_CODE_HEADER
      variant = @variants_by_code[row[header].to_s.strip]
      if variant.nil?
        result.skipped += 1
        result.errors << { line: line,
                           reason: "#{self.class::VARIANT_CODE_LABEL}が存在しません: #{row[header]}" }
        next
      end
      quantity, quantity_error = parse_integer(row["quantity"], "個数", required: true, range: 1..)
      if quantity_error
        result.skipped += 1
        result.errors << { line: line, reason: "個数が不正です: #{row['quantity']}" }
        next
      end
      pairs << [ variant, quantity ]
    end
    pairs
  end

  # --- 以下はサブクラスが実装する差分 ---

  # 対象固有のコード解決（顧客・仕入先・倉庫・既存番号など）を一括で
  # 引いておく。必要なサブクラスだけが上書きする
  def preload_references(_table); end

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
