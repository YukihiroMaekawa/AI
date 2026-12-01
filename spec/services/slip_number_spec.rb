# frozen_string_literal: true

require "rails_helper"

# 伝票番号の採番ルール（箱割り時に箱ごとに採番）の定義そのものを固定する
RSpec.describe SlipNumber do
  it "box slip number is DSP packing date plus order id and two-digit sequence" do
    order = orders(:ord_001)
    base = "DSP-20261201-#{format('%06d', order.id % 1_000_000)}"

    expect(SlipNumber.for_box(order, 1, on: Date.new(2026, 12, 1))).to eq("#{base}-01")
    expect(SlipNumber.for_box(order, 12, on: Date.new(2026, 12, 1))).to eq("#{base}-12")
  end

  it "box slip number defaults to today as the packing date" do
    order = orders(:ord_001)

    # 既定の日付が「今日」であることを、時刻を固定して具体値で検証する
    # （期待値を実行時の日付から組み立てると、日付の取り違えを検出できないため）
    travel_to Time.zone.local(2026, 12, 1, 12, 0, 0) do
      expected = "DSP-20261201-#{format('%06d', order.id % 1_000_000)}-01"
      expect(SlipNumber.for_box(order, 1)).to eq(expected)
    end
  end
end
