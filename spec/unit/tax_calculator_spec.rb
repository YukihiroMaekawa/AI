# frozen_string_literal: true

require_relative "unit_helper"

# 消費税計算の共通ルール（発注・注文で共用する SSoT）のスペック。
RSpec.describe TaxCalculator do
  def line(amount:, tax_rate:)
    Struct.new(:amount, :tax_rate).new(amount, tax_rate)
  end

  it "選択できる税率は10%と8%" do
    expect(described_class::RATES).to eq([ 10, 8 ])
    expect(described_class.rate_options).to eq(
      [ { value: 10, label: "10%" }, { value: 8, label: "8%" } ]
    )
  end

  it "税率ごとに課税対象額を合計してから1円未満を切り捨てる" do
    lines = [ line(amount: 15, tax_rate: 10), line(amount: 15, tax_rate: 10),
              line(amount: 99, tax_rate: 8) ]

    expect(described_class.breakdown(lines)).to eq([
      { tax_rate: 10, taxable_amount: 30, tax_amount: 3 },
      { tax_rate: 8, taxable_amount: 99, tax_amount: 7 }
    ])
    expect(described_class.tax_total(lines)).to eq(10)
  end

  it "明細がなければ内訳は空で税額は0" do
    expect(described_class.breakdown([])).to eq([])
    expect(described_class.tax_total([])).to eq(0)
  end
end
