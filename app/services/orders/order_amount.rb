# frozen_string_literal: true

# 注文の金額計算（税抜小計・税率ごとの内訳・税額合計・税込合計）。
# 明細（priced? / amount / tax_rate を持つ行の並び）だけから決まる純粋な
# 計算で、Order モデルからは委譲される。税額の端数処理ルールは
# TaxCalculator が正（発注と共用）。
#
# 商品価格が未設定の明細を含む注文は金額未確定として扱い、金額は nil
# （画面では「未設定」）、内訳は空配列になる。0円とは区別する。
class Orders::OrderAmount
  def initialize(lines)
    @lines = lines
  end

  # 金額が確定しているか（全明細に単価のスナップショットがあるか）
  def priced?
    @lines.any? && @lines.all?(&:priced?)
  end

  # 税抜小計（明細金額の合計、円）。金額未確定なら nil
  def subtotal
    return nil unless priced?

    @lines.sum(&:amount)
  end

  # 税率ごとの内訳（税率の高い順、計算ルールは TaxCalculator が正）。
  # 金額未確定なら空配列
  def tax_breakdown
    return [] unless priced?

    TaxCalculator.breakdown(@lines)
  end

  # 税額合計（円）。金額未確定なら nil
  def tax_total
    return nil unless priced?

    TaxCalculator.tax_total(@lines)
  end

  # 合計金額（税込、円）。金額未確定なら nil
  def total_amount
    return nil unless priced?

    subtotal + tax_total
  end
end
