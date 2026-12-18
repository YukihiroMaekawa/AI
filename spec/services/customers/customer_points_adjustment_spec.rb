# frozen_string_literal: true

require "rails_helper"

# 顧客ポイントの手動増減（C2相当）: お金に準ずる残高増減のため、
# 残高 × 方向（増やす・減らす）× ポイント数（0・1・残高と同額・残高超過・
# 負数・非数値）の組み合わせと、理由・台帳・注文ポイント処理との
# 組み合わせを固定する。
RSpec.describe "Customers::CustomerPoints manual adjustment" do
  def build_customer(balance:, code: "CUS-ADJ-#{SecureRandom.hex(2).upcase}")
    Customer.create!(code: code, name: "調整顧客", point_balance: balance)
  end

  def adjust(customer, direction:, points:, reason: nil)
    Customers::CustomerPoints::Adjust.call(customer, direction: direction, points: points, reason: reason)
  end

  describe "balance x direction x points combinations" do
    # [残高, 方向, ポイント数, 成否, 調整後残高]
    [
      [ 0, "increase", 1, true, 1 ],
      [ 0, "increase", 100, true, 100 ],
      [ 10, "increase", 1, true, 11 ],
      [ 10, "increase", 10, true, 20 ],
      [ 0, "decrease", 1, false, 0 ],
      [ 10, "decrease", 1, true, 9 ],
      [ 10, "decrease", 10, true, 0 ],
      [ 10, "decrease", 11, false, 10 ]
    ].each do |balance, direction, points, ok, after|
      it "balance=#{balance} #{direction} #{points}pt -> #{ok ? 'adjusts' : 'rejects'}, " \
         "balance #{after}" do
        customer = build_customer(balance: balance)

        if ok
          transaction = adjust(customer, direction: direction, points: points)
          expect(transaction.kind).to eq("manual_#{direction}")
          expect(transaction.points).to eq(points)
          expect(transaction.balance_after).to eq(after)
          expect(transaction.order).to be_nil
          expect(transaction.order_number).to be_nil
          expect(customer.point_transactions.count).to eq(1)
        else
          expect {
            adjust(customer, direction: direction, points: points)
          }.to raise_error(Customers::CustomerPoints::ExceedsBalance)
          expect(customer.point_transactions).to be_empty
        end
        expect(customer.reload.point_balance).to eq(after)
      end
    end

    # ポイント数の入力値の全組み合わせ（方向によらず1以上の整数のみ）
    [ 0, -1, -100, "0", "-5", "abc", "1.5", 1.5, "", nil ].each do |points|
      %w[increase decrease].each do |direction|
        it "rejects points=#{points.inspect} for #{direction} without touching the balance" do
          customer = build_customer(balance: 10)

          expect {
            adjust(customer, direction: direction, points: points)
          }.to raise_error(Customers::CustomerPoints::InvalidAdjustment)
          expect(customer.reload.point_balance).to eq(10)
          expect(customer.point_transactions).to be_empty
        end
      end
    end

    it "accepts an integer string for points" do
      customer = build_customer(balance: 10)
      transaction = adjust(customer, direction: "increase", points: "5")
      expect(transaction.points).to eq(5)
      expect(customer.reload.point_balance).to eq(15)
    end

    # 方向の入力値の組み合わせ
    [ nil, "", "up", "INCREASE", "earned" ].each do |direction|
      it "rejects direction=#{direction.inspect} without touching the balance" do
        customer = build_customer(balance: 10)

        expect {
          adjust(customer, direction: direction, points: 5)
        }.to raise_error(Customers::CustomerPoints::InvalidAdjustment)
        expect(customer.reload.point_balance).to eq(10)
        expect(customer.point_transactions).to be_empty
      end
    end
  end

  describe "reason" do
    it "records the reason in the ledger" do
      customer = build_customer(balance: 0)
      transaction = adjust(customer, direction: "increase", points: 100,
                                     reason: "キャンペーン特典")
      expect(transaction.reason).to eq("キャンペーン特典")
    end

    it "strips surrounding whitespace and stores blank reasons as nil" do
      customer = build_customer(balance: 0)
      expect(adjust(customer, direction: "increase", points: 1, reason: "  補填  ").reason)
        .to eq("補填")
      expect(adjust(customer, direction: "increase", points: 1, reason: "   ").reason)
        .to be_nil
      expect(adjust(customer, direction: "increase", points: 1, reason: nil).reason)
        .to be_nil
    end

    it "rejects a reason longer than 255 characters without touching the balance" do
      customer = build_customer(balance: 10)

      expect {
        adjust(customer, direction: "increase", points: 5, reason: "あ" * 256)
      }.to raise_error(Customers::CustomerPoints::InvalidAdjustment)
      expect(customer.reload.point_balance).to eq(10)
      expect(customer.point_transactions).to be_empty
    end

    it "accepts a reason of exactly 255 characters" do
      customer = build_customer(balance: 0)
      transaction = adjust(customer, direction: "increase", points: 5, reason: "あ" * 255)
      expect(transaction.reason.length).to eq(255)
    end
  end

  describe "ledger consistency" do
    it "chains balance_after across consecutive adjustments" do
      customer = build_customer(balance: 50)
      adjust(customer, direction: "increase", points: 30, reason: "追加")
      adjust(customer, direction: "decrease", points: 80, reason: "全額削減")
      adjust(customer, direction: "increase", points: 5)

      transactions = customer.point_transactions.reorder(:id)
      expect(transactions.map(&:kind))
        .to eq(%w[manual_increase manual_decrease manual_increase])
      expect(transactions.map(&:signed_points)).to eq([ 30, -80, 5 ])
      expect(transactions.map(&:balance_after)).to eq([ 80, 0, 5 ])
      expect(customer.reload.point_balance).to eq(5)
    end

    it "judges the decrease against the locked latest balance, not a stale copy" do
      customer = build_customer(balance: 100)
      stale = Customer.find(customer.id)
      adjust(customer, direction: "decrease", points: 90)

      # 古い残高（100pt）を持つ別インスタンスからの減算でも、
      # ロック後の最新残高（10pt）で判定される
      expect {
        adjust(stale, direction: "decrease", points: 50)
      }.to raise_error(Customers::CustomerPoints::ExceedsBalance)
      expect(customer.reload.point_balance).to eq(10)
      expect(customer.point_transactions.count).to eq(1)
    end

    it "keeps the customer undeletable once a manual adjustment exists" do
      customer = build_customer(balance: 0)
      adjust(customer, direction: "increase", points: 10)

      expect(customer.destroy).to be_falsey
      expect(customer.errors[:base]).to be_present
    end
  end

  describe "combination with order point handling" do
    def build_order(customer:, used_points:)
      order = Order.new(
        payment_method: "credit_card",
        customer: customer, used_points: used_points,
        order_number: "ORD-ADJ-#{SecureRandom.hex(3).upcase}",
        recipient_name: "調整太郎", recipient_address: "東京都千代田区1-1-1",
        delivery_date: Date.new(2026, 12, 20), status: "pending"
      )
      # ポイント利用は金額確定注文のみのため、商品に価格を付ける
      product = product_variants(:one)
      product.update!(price: 1000, tax_rate: 10) if product.price.nil?
      order.order_lines.build(product_variant: product_variant_of(product), quantity: 1)
      order
    end

    it "allows redeeming points granted by a manual increase" do
      customer = build_customer(balance: 0)
      adjust(customer, direction: "increase", points: 30, reason: "特典")

      order = build_order(customer: customer, used_points: 30)
      expect(order.save).to be_truthy
      expect(customer.reload.point_balance).to eq(0)
      expect(customer.point_transactions.reorder(:id).map(&:kind))
        .to eq(%w[manual_increase redeemed])
    end

    it "rejects a manual decrease that would go below the post-redemption balance" do
      customer = build_customer(balance: 50)
      order = build_order(customer: customer, used_points: 40)
      expect(order.save).to be_truthy

      expect {
        adjust(customer, direction: "decrease", points: 11)
      }.to raise_error(Customers::CustomerPoints::ExceedsBalance)
      adjust(customer, direction: "decrease", points: 10)
      expect(customer.reload.point_balance).to eq(0)
    end
  end
end
