# frozen_string_literal: true

# 消費税の計算ルール（SSoT）。発注と注文で共用する。
# - 税額は税率ごとに課税対象額（税抜金額の合計）を合計し、税率を掛けて
#   1円未満を切り捨てる（税率ごとに1回だけ端数処理する。
#   明細ごとの切り捨てはしない）
# - 合計 = 税抜小計 + 税額合計
class TaxCalculator
  # 選択できる消費税率（%）。標準税率と軽減税率のみ
  RATES = [ 10, 8 ].freeze

  def self.rate_options
    RATES.map { |rate| { value: rate, label: "#{rate}%" } }
  end

  # 税率ごとの内訳（税率の高い順）。
  # lines は amount（税抜金額）と tax_rate を持つ明細の並び。
  # [{ tax_rate:, taxable_amount:, tax_amount: }, ...] で、明細のある税率だけ返す
  def self.breakdown(lines)
    lines.group_by(&:tax_rate)
         .sort_by { |rate, _grouped| -rate }
         .map do |rate, grouped|
      taxable = grouped.sum(&:amount)
      { tax_rate: rate, taxable_amount: taxable, tax_amount: taxable * rate / 100 }
    end
  end

  # 税額合計（円）
  def self.tax_total(lines)
    breakdown(lines).sum { |row| row[:tax_amount] }
  end
end
