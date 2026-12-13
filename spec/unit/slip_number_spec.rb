# frozen_string_literal: true

require_relative "unit_helper"

# 伝票番号の採番ルール（箱割り時に箱ごとに採番）の定義そのものを固定する。
# 注文は id だけを使うので、モデルではなく最小のダブルで代用する（ロンドン派）。
RSpec.describe Shipping::SlipNumber do
  let(:order) { Data.define(:id).new(id: 123) }

  it "box slip number is DSP packing date plus order id and two-digit sequence" do
    expect(Shipping::SlipNumber.for_box(order, 1, on: Date.new(2026, 12, 1))).to eq("DSP-20261201-000123-01")
    expect(Shipping::SlipNumber.for_box(order, 12, on: Date.new(2026, 12, 1))).to eq("DSP-20261201-000123-12")
  end

  it "pads the order id to six digits and truncates beyond six digits" do
    big_order = Data.define(:id).new(id: 1_234_567)

    expect(Shipping::SlipNumber.for_box(big_order, 1, on: Date.new(2026, 12, 1))).to eq("DSP-20261201-234567-01")
  end

  it "box slip number defaults to today as the packing date" do
    # 既定の日付が「今日」であることを、今日の日付をスタブして具体値で検証する
    # （期待値を実行時の日付から組み立てると、日付の取り違えを検出できないため）
    allow(Time.zone).to receive(:today).and_return(Date.new(2026, 12, 1))

    expect(Shipping::SlipNumber.for_box(order, 1)).to eq("DSP-20261201-000123-01")
  end
end
