# frozen_string_literal: true

require "csv"

# CSVエクスポートの共通骨格。
# 一覧の絞り込み済みスコープを受け取り、ヘッダー行＋データ行のCSV文字列を返す。
# 対象ごとの差分はサブクラスが実装する:
# - 定数 HEADERS（列定義。取り込みと往復できるよう、取り込み側の定義を正とする）
# - rows_for（1レコードから出力行（配列）の列挙。明細行単位で出す対象は
#   1レコードから複数行を返す）
class BaseCsvExporter
  def self.export(scope)
    new(scope).export
  end

  def initialize(scope)
    @scope = scope
  end

  def export
    CSV.generate do |csv|
      csv << self.class::HEADERS
      @scope.each do |record|
        rows_for(record).each { |row| csv << row }
      end
    end
  end

  private

  # 1レコード分の出力行を配列の列挙で返す
  def rows_for(_record)
    raise NotImplementedError, "#{self.class} は rows_for を実装してください"
  end
end
