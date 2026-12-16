# frozen_string_literal: true

# 明細を持つヘッダー（注文・入庫予定・発注）のシリアライザ共通部品。
# 明細ラベルと個数の整形と、一覧表示用のサマリー（先頭明細のラベル＋他N件）を提供する。
# 利用側は line_records を実装し、単位に応じて line_label を上書きする
# （注文は販売用商品CD、入庫・発注はSKU）。
module LineSummary
  # 明細（ラベルと個数）
  def lines
    line_records.map { |line|
      { product_label: line_label(line), quantity: line.quantity }
    }
  end

  # base に明細を加えた形（一覧画面で使う）
  def with_lines
    base.merge(lines: lines)
  end

  private

  # 一覧表示用のサマリー（先頭明細のラベル＋他N件）
  def product_summary_label
    records = line_records
    return "" if records.empty?

    "#{line_label(records.first)}#{records.size > 1 ? " 他#{records.size - 1}件" : ''}"
  end

  def line_label(line)
    line.product_variant.label
  end

  def line_records
    raise NotImplementedError, "#{self.class} は line_records を実装してください"
  end
end
