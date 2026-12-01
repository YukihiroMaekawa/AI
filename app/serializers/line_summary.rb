# frozen_string_literal: true

# 明細を持つヘッダー（注文・入庫予定）のシリアライザ共通部品。
# 明細（商品ラベルと個数）の整形と、一覧表示用の商品サマリー
# （先頭明細のラベル＋他N件）を提供する。
# 利用側は line_records（明細レコードの並び）を実装する。
module LineSummary
  # 明細（商品ラベルと個数）
  def lines
    line_records.map { |line|
      { product_label: line.product.label, quantity: line.quantity }
    }
  end

  # base に明細を加えた形（一覧画面で使う）
  def with_lines
    base.merge(lines: lines)
  end

  private

  # 一覧表示用の商品サマリー（先頭明細のラベル＋他N件）
  def product_summary_label
    records = line_records
    return "" if records.empty?

    "#{records.first.product.label}#{records.size > 1 ? " 他#{records.size - 1}件" : ''}"
  end

  def line_records
    raise NotImplementedError, "#{self.class} は line_records を実装してください"
  end
end
