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

  describe ".merge_breakdowns" do
    it "複数の内訳を税率ごとに積み上げ、税率の高い順に返す" do
      breakdowns = [
        [ { tax_rate: 8, taxable_amount: 500, tax_amount: 40 },
          { tax_rate: 10, taxable_amount: 2000, tax_amount: 200 } ],
        [ { tax_rate: 10, taxable_amount: 999, tax_amount: 99 } ]
      ]

      expect(described_class.merge_breakdowns(breakdowns)).to eq([
        { tax_rate: 10, taxable_amount: 2999, tax_amount: 299 },
        { tax_rate: 8, taxable_amount: 500, tax_amount: 40 }
      ])
    end

    it "端数処理済みの税額を再計算せずそのまま合算する" do
      # 明細全体で再計算すると 18 * 10% = 1 になるが、
      # 内訳ごとに切り捨てた 0 + 0 を保つ
      breakdowns = [
        [ { tax_rate: 10, taxable_amount: 9, tax_amount: 0 } ],
        [ { tax_rate: 10, taxable_amount: 9, tax_amount: 0 } ]
      ]

      expect(described_class.merge_breakdowns(breakdowns)).to eq([
        { tax_rate: 10, taxable_amount: 18, tax_amount: 0 }
      ])
    end

    it "内訳がなければ空を返す" do
      expect(described_class.merge_breakdowns([])).to eq([])
      expect(described_class.merge_breakdowns([ [], [] ])).to eq([])
    end

    it "片方の税率だけの内訳もそのまま返す" do
      breakdowns = [ [ { tax_rate: 8, taxable_amount: 100, tax_amount: 8 } ] ]

      expect(described_class.merge_breakdowns(breakdowns)).to eq([
        { tax_rate: 8, taxable_amount: 100, tax_amount: 8 }
      ])
    end
  end
end
