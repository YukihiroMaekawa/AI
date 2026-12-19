# frozen_string_literal: true

# CSVセルの値の解釈（整数・真偽値・日付）の共通部品。
# BaseCsvImporter と、行解析を委譲されるパーサー（例:
# Products::ProductCsvRowParser）が共用する。戻り値はすべて
# [解釈した値, エラー理由] で、エラー理由はそのままスキップ理由に使える
# 文言にする。空欄の扱いは項目ごとに違うため、呼び出し側が
# required などで指定する。
module CsvValueParsing
  TRUE_VALUES = %w[true 1].freeze
  FALSE_VALUES = %w[false 0].freeze

  private

  # 整数列を解釈する。空欄は任意項目なら nil、必須項目ならエラー。
  # range を指定すると範囲外もエラーにする。
  def parse_integer(value, label, required: false, range: nil)
    text = value.to_s.strip
    return [ nil, "#{label}が未入力です" ] if text.empty? && required
    return [ nil, nil ] if text.empty?

    number = Integer(text, exception: false)
    return [ nil, "#{label}が不正です: #{text}" ] if number.nil?
    return [ nil, "#{label}が不正です: #{text}" ] if range && !range.cover?(number)

    [ number, nil ]
  end

  # 真偽値列は true/false・1/0 を受け付け、空欄は false とする
  def parse_boolean(value, label)
    text = value.to_s.strip.downcase
    return [ false, nil ] if text.empty? || FALSE_VALUES.include?(text)
    return [ true, nil ] if TRUE_VALUES.include?(text)

    [ nil, "#{label}が不正です: #{value}" ]
  end

  # 日付列は ISO 形式（YYYY-MM-DD）を受け付け、空欄は nil とする
  def parse_date(value, label)
    text = value.to_s.strip
    return [ nil, nil ] if text.empty?

    [ Date.iso8601(text), nil ]
  rescue Date::Error
    [ nil, "#{label}が不正です: #{text}" ]
  end
end
