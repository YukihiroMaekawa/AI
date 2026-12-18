# frozen_string_literal: true

require "rails_helper"

# 顧客ランクと還元率（C2相当）: お金に準ずるポイント付与のため、
# ランク境界 × 累計の定義（ステータス・価格未設定・返品）×
# 付与（還元率・切り捨て・閾値跨ぎ）の組み合わせを固定する。
RSpec.describe Customers::CustomerRank do
  def build_customer(balance: 0)
    Customer.create!(code: "CUS-RK-#{SecureRandom.hex(2).upcase}",
                     name: "ランク顧客", point_balance: balance)
  end

  # 明細1行の注文。unit_price が nil なら価格未設定の明細になる
  def build_order(customer:, status: "shipped", unit_price: 10_000, tax_rate: 10,
                  quantity: 1, used_points: 0)
    order = Order.new(
      payment_method: "credit_card",
      customer: customer, used_points: used_points,
      order_number: "ORD-RK-#{SecureRandom.hex(3).upcase}",
      recipient_name: "ランク太郎", recipient_address: "東京都千代田区1-1-1",
      delivery_date: Date.new(2026, 12, 20), status: status
    )
    order.order_lines.build(product_variant: product_variants(:one), quantity: quantity,
                            unit_price: unit_price, tax_rate: tax_rate)
    order.save!
    order
  end

  describe "tier boundaries" do
    [
      # [累計購入金額, ランク, 還元率]
      [ 0, 1, 1 ],
      [ 99_999, 1, 1 ],
      [ 100_000, 2, 2 ],
      [ 299_999, 2, 2 ],
      [ 300_000, 3, 3 ],
      [ 499_999, 3, 3 ],
      [ 500_000, 4, 4 ],
      [ 999_999, 4, 4 ],
      [ 1_000_000, 5, 5 ],
      [ 10_000_000, 5, 5 ]
    ].each do |amount, rank, rate|
      it "cumulative=#{amount} -> rank #{rank} at #{rate}%" do
        tier = described_class.tier_for(amount)
        expect(tier[:rank]).to eq(rank)
        expect(tier[:point_rate_percent]).to eq(rate)
      end
    end
  end

  describe "cumulative purchase amount" do
    it "sums tax-included totals of shipped orders across tax rates" do
      customer = build_customer
      build_order(customer: customer, unit_price: 10_000, tax_rate: 10) # 税込11,000
      build_order(customer: customer, unit_price: 10_000, tax_rate: 8) # 税込10,800

      expect(described_class.cumulative_amount(customer)).to eq(21_800)
      expect(customer.rank).to eq(1)
    end

    it "counts returned orders net of the returned boxes" do
      customer = build_customer
      # 箱の実体が無い注文は返品割合0として数える（返品箱がある場合の
      # 純額化は customer_points_return_revocation_spec で固定する）
      build_order(customer: customer, status: "partially_returned")
      build_order(customer: customer, status: "fully_returned")

      expect(described_class.cumulative_amount(customer)).to eq(22_000)
    end

    it "excludes orders that have not completed shipping and cancelled orders" do
      customer = build_customer
      %w[pending allocated packed cancelled].each do |status|
        build_order(customer: customer, status: status)
      end

      expect(described_class.cumulative_amount(customer)).to eq(0)
    end

    it "excludes unpriced orders and orders mixing priced and unpriced lines" do
      customer = build_customer
      build_order(customer: customer, unit_price: nil)
      mixed = build_order(customer: customer, unit_price: 10_000)
      mixed.order_lines.create!(product_variant: product_variants(:two), quantity: 1,
                                unit_price: nil, tax_rate: 10)

      expect(described_class.cumulative_amount(customer)).to eq(0)
    end

    it "truncates tax per order and tax rate like TaxCalculator" do
      customer = build_customer
      # 税抜199円×2注文。注文ごとに税19円（切り捨て）で税込218円×2
      2.times { build_order(customer: customer, unit_price: 199, tax_rate: 10) }

      expect(described_class.cumulative_amount(customer)).to eq(436)
    end

    it "counts a zero-priced shipped order as zero" do
      customer = build_customer
      build_order(customer: customer, unit_price: 0)

      expect(described_class.cumulative_amount(customer)).to eq(0)
    end

    it "aggregates multiple customers at once, defaulting to zero" do
      rich = build_customer
      poor = build_customer
      build_order(customer: rich, unit_price: 100_000) # 税込110,000

      infos = described_class.infos_for([ rich, poor ])
      expect(infos[rich.id]).to include(rank: 2, point_rate_percent: 2,
                                        cumulative_purchase_amount: 110_000)
      expect(infos[poor.id]).to include(rank: 1, point_rate_percent: 1,
                                        cumulative_purchase_amount: 0)
    end
  end

  describe "earn by rank rate" do
    it "earns 1% of the tax-included total at rank 1, truncating below one point" do
      customer = build_customer
      order = build_order(customer: customer, unit_price: 181) # 税込199円

      Customers::CustomerPoints::Earn.call(order)

      expect(order.reload.earned_points).to eq(1)
      expect(customer.reload.point_balance).to eq(1)
    end

    it "earns nothing when the truncated points are zero" do
      customer = build_customer
      order = build_order(customer: customer, unit_price: 90) # 税込99円

      Customers::CustomerPoints::Earn.call(order)

      expect(order.reload.earned_points).to eq(0)
      expect(order.points_earned_at).to be_nil
      expect(customer.reload.point_balance).to eq(0)
      expect(PointTransaction.where(order_id: order.id)).to be_empty
    end

    it "earns nothing for an unpriced order" do
      customer = build_customer
      order = build_order(customer: customer, unit_price: nil, quantity: 100)

      Customers::CustomerPoints::Earn.call(order)

      expect(customer.reload.point_balance).to eq(0)
      expect(PointTransaction.where(order_id: order.id)).to be_empty
    end

    it "applies the higher rate when the order itself crosses a threshold" do
      customer = build_customer
      build_order(customer: customer, unit_price: 90_000) # 累計99,000円
      order = build_order(customer: customer, unit_price: 2_000) # 税込2,200円で累計101,200円

      Customers::CustomerPoints::Earn.call(order)

      # 当該注文を含む累計でランク2（2%）として付与する
      expect(order.reload.earned_points).to eq(44)
      expect(customer.reload.point_balance).to eq(44)
      expect(customer.rank).to eq(2)
    end

    it "earns 5% at rank 5" do
      customer = build_customer
      build_order(customer: customer, unit_price: 1_000_000) # 累計1,100,000円
      order = build_order(customer: customer, unit_price: 10_000) # 税込11,000円

      Customers::CustomerPoints::Earn.call(order)

      expect(order.reload.earned_points).to eq(550)
      expect(customer.reload.point_balance).to eq(550)
    end

    it "does not refund used points when cancelling after earning" do
      customer = build_customer(balance: 100)
      order = build_order(customer: customer, status: "pending",
                          unit_price: 10_000, used_points: 30)
      expect(customer.reload.point_balance).to eq(70)
      order.update!(status: "shipped")
      Customers::CustomerPoints::Earn.call(order) # (税込11,000円 - 30pt) × 1% = 109pt
      expect(customer.reload.point_balance).to eq(179)

      # キャンセルは未出荷のみのため、出荷済みからの遷移は直接更新で再現し、
      # 返還ガード（付与済みは返還しない）だけを確認する
      order.update!(status: "cancelled")

      expect(customer.reload.point_balance).to eq(179)
      expect(PointTransaction.where(order_id: order.id).order(:id).map(&:kind))
        .to eq(%w[redeemed earned])
    end
  end
end
