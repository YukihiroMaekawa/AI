# frozen_string_literal: true

require "csv"

# CSVエクスポートの共通骨格。
# 一覧の絞り込み済みスコープを受け取り、ヘッダー行＋データ行のCSV文字列を返す。
# 対象ごとの差分はサブクラスが実装する:
# - 定数 HEADERS（列定義。取り込みと往復できるよう、取り込み側の定義を正とする）
# - rows_for（1レコードから出力行（配列）の列挙。明細行単位で出す対象は
#   1レコードから複数行を返す）
#
# 文字列セルは表計算ソフトの数式として解釈されないよう無害化する
# （CSVインジェクション対策）。= + - @ | % やタブ・改行で始まる値
# （先行する空白は表計算ソフト側で読み飛ばされるため、それも含める）は
# 先頭にシングルクォートを付けて文字列として扱わせる。数値セルは
# そのまま出す（負の数値を文字列化しない）。
class BaseCsvExporter
  # 数式・コマンドとして解釈され得る先行文字（OWASP の CSV Injection 対策に準拠）
  FORMULA_LEADING_PATTERN = /\A[ \t\r\n]*[=+\-@|%\t\r]/

  def self.call(scope)
    new(scope).call
  end

  def initialize(scope)
    @scope = scope
  end

  def call
    CSV.generate do |csv|
      csv << self.class::HEADERS
      @scope.each do |record|
        rows_for(record).each { |row| csv << row.map { |cell| escape_cell(cell) } }
      end
    end
  end

  private

  # 数式として解釈され得る文字列セルを無害化する
  def escape_cell(cell)
    return cell unless cell.is_a?(String)
    return cell unless cell.match?(FORMULA_LEADING_PATTERN)

    "'#{cell}"
  end

  # 1レコード分の出力行を配列の列挙で返す
  def rows_for(_record)
    raise NotImplementedError, "#{self.class} は rows_for を実装してください"
  end
end
