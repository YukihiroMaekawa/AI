# frozen_string_literal: true

# 注文の金額計算（税抜小計・税率ごとの内訳・税額合計・税込合計）。
# 明細（priced? / amount / tax_rate を持つ行の並び）と使用ポイントだけから
# 決まる純粋な計算で、Order モデルからは委譲される。税額の端数処理
# ルールは TaxCalculator が正（発注と共用）。
#
# 販売金額が未設定の明細を含む注文は金額未確定として扱い、金額は nil
# （画面では「未設定」）、内訳は空配列になる。0円とは区別する。
# クーポン割引は税込合計から引く（確定した割引額のスナップショットが
# 明細にあり、ここではその合計を引くだけ。計算ルールは
# Coupons::DiscountCalculator が正）。
# ポイント割引はクーポン割引後の金額から 1pt = 1円で引く。使用ポイントが
# クーポン後の金額を超える注文は登録時に弾く（OrderPointHandling）が、
# 既存注文の表示で合計が負にならないよう、ここでも上限で止める。
class Orders::OrderAmount
  def initialize(lines, used_points: 0)
    @lines = lines
    @used_points = used_points.to_i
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

  # クーポン割引額の合計（円）。金額未確定なら nil。
  # 税込合計を超える分は引かない（合計が負にならない）
  def discount_total
    return nil unless priced?

    [ @lines.sum { |line| line_discount(line) }, gross_total ].min
  end

  # ポイント割引前の合計（税込・クーポン割引後、円）。
  # 使用ポイントの上限（この金額まで使える）の基準になる。
  # 金額未確定なら nil
  def total_before_points
    return nil unless priced?

    gross_total - discount_total
  end

  # ポイント割引額（円、1pt = 1円）。金額未確定なら nil。
  # クーポン割引後の金額を超える分は引かない（合計が負にならない）
  def point_discount_amount
    return nil unless priced?

    [ @used_points, total_before_points ].min
  end

  # 合計金額（税込・クーポン割引後・ポイント割引後、円）。
  # ポイント付与と顧客ランク累計の基礎額もこの金額（ポイント支払い分は
  # 付与対象にしない）。金額未確定なら nil
  def total_amount
    return nil unless priced?

    total_before_points - point_discount_amount
  end

  private

  def gross_total
    subtotal + tax_total
  end

  def line_discount(line)
    line.respond_to?(:coupon_discount_amount) ? line.coupon_discount_amount.to_i : 0
  end
end
