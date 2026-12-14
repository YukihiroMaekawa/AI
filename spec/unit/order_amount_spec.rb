# frozen_string_literal: true

require_relative "unit_helper"

# 注文の金額計算（Orders::OrderAmount）のスペック。明細はスタブ入力で与え、
# 整形・計算結果だけを検証する（開発ルール12のスタブ入力化）。
# 注文を通した金額・スナップショットの組み合わせ検証は
# spec/models/order_amount_spec.rb（C2）が担う。
RSpec.describe Orders::OrderAmount do
  def line(amount:, tax_rate:, priced: true, coupon_discount_amount: 0)
    Struct.new(:amount, :tax_rate, :coupon_discount_amount) do
      define_method(:priced?) { priced }
    end.new(amount, tax_rate, coupon_discount_amount)
  end

  it "全明細に価格があれば小計・内訳・税額・合計を返す" do
    amount = described_class.new([
      line(amount: 3000, tax_rate: 10),
      line(amount: 1000, tax_rate: 8)
    ])

    expect(amount.priced?).to be(true)
    expect(amount.subtotal).to eq(4000)
    expect(amount.tax_breakdown).to eq([
      { tax_rate: 10, taxable_amount: 3000, tax_amount: 300 },
      { tax_rate: 8, taxable_amount: 1000, tax_amount: 80 }
    ])
    expect(amount.tax_total).to eq(380)
    expect(amount.total_amount).to eq(4380)
  end

  it "価格未設定の明細を含むと金額未確定（nil・内訳は空）になる" do
    amount = described_class.new([
      line(amount: 3000, tax_rate: 10),
      line(amount: nil, tax_rate: nil, priced: false)
    ])

    expect(amount.priced?).to be(false)
    expect(amount.subtotal).to be_nil
    expect(amount.tax_breakdown).to eq([])
    expect(amount.tax_total).to be_nil
    expect(amount.total_amount).to be_nil
  end

  it "明細がなければ金額未確定になる" do
    amount = described_class.new([])

    expect(amount.priced?).to be(false)
    expect(amount.total_amount).to be_nil
  end

  it "0円の明細は金額確定として0を返す（未設定と区別する）" do
    amount = described_class.new([ line(amount: 0, tax_rate: 10) ])

    expect(amount.priced?).to be(true)
    expect(amount.subtotal).to eq(0)
    expect(amount.total_amount).to eq(0)
  end
end

RSpec.describe "Orders::OrderAmount point discount" do
  def line(amount:, tax_rate:, coupon_discount_amount: 0)
    Struct.new(:amount, :tax_rate, :coupon_discount_amount) do
      def priced?
        true
      end
    end.new(amount, tax_rate, coupon_discount_amount)
  end

  it "ポイント割引はクーポン割引後の金額から1pt=1円で引く" do
    amount = Orders::OrderAmount.new(
      [ line(amount: 2000, tax_rate: 10, coupon_discount_amount: 500) ],
      used_points: 300
    )

    expect(amount.discount_total).to eq(500)
    expect(amount.total_before_points).to eq(1700)
    expect(amount.point_discount_amount).to eq(300)
    expect(amount.total_amount).to eq(1400)
  end

  it "使用ポイントがクーポン後の金額を超えても合計は0円まで" do
    amount = Orders::OrderAmount.new(
      [ line(amount: 1000, tax_rate: 10) ], used_points: 5000
    )

    expect(amount.point_discount_amount).to eq(1100)
    expect(amount.total_amount).to eq(0)
  end
end
