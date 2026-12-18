# frozen_string_literal: true

require "rails_helper"

# ポイント改善1（利用ポイントの金額反映と上限）の複合条件（C2相当）:
# お金に準ずるため、残高 × 注文金額（クーポン割引後）× 使用ポイントの
# 大小関係と、金額反映・付与基礎・ランク累計・注文編集を実DBで固定する。
# 1pt = 1円の割引で、使える上限は残高とクーポン割引後の注文金額の
# 小さい方。
RSpec.describe "Customers::CustomerPoints amount discount" do
  # 税抜1,000円・税率10%で1個税込1,100円の商品
  let(:item) do
    create_product(code: "PT-AMT-ITEM", name: "金額商品", category: "食品",
                    weight_grams: 100, packing_type: "small", price: 1000, tax_rate: 10)
  end
  let(:coupon_product) do
    create_product(code: "PT-AMT-COUPON", name: "クーポン商品", category: "クーポン",
                    weight_grams: 1, packing_type: "small", price: 0, tax_rate: 10,
                    coupon: true)
  end

  def build_customer(balance:)
    Customer.create!(code: "CUS-AMT-#{SecureRandom.hex(2).upcase}",
                     name: "金額顧客", point_balance: balance)
  end

  def build_order(customer:, used_points: 0, quantity: 1, product: item,
                  with_coupon: false)
    order = Order.new(
      payment_method: "credit_card",
      customer: customer, used_points: used_points,
      order_number: "ORD-AMT-#{SecureRandom.hex(3).upcase}",
      recipient_name: "金額太郎", recipient_address: "東京都千代田区1-1-1",
      delivery_date: Date.current + 7, status: "pending"
    )
    lines = [ { product_variant_id: product.id, quantity: quantity } ]
    lines << { product_variant_id: coupon_product.id, quantity: 1 } if with_coupon
    order.build_lines(lines)
    order
  end

  def create_fixed_coupon(discount_value: 500)
    coupon = Coupon.create!(code: "PT-AMT-CPN", name: "金額クーポン",
                            discount_type: "fixed", discount_value: discount_value,
                            starts_on: Date.current - 1, all_customers: true)
    ProductVariantCoupon.create!(product_variant: coupon_product, coupon: coupon)
    coupon
  end

  describe "上限（残高と注文金額の小さい方）と金額反映" do
    # 注文金額は税込1,100円。 [残高, 使用, 登録可否, 合計金額, 登録後残高]
    [
      [ 2000, 0, true, 1100, 2000 ],
      [ 2000, 1, true, 1099, 1999 ],
      [ 2000, 1099, true, 1, 901 ],
      [ 2000, 1100, true, 0, 900 ],
      [ 2000, 1101, false, nil, 2000 ],
      [ 500, 500, true, 600, 0 ],
      [ 500, 501, false, nil, 500 ],
      [ 500, 1100, false, nil, 500 ],
      [ 0, 1, false, nil, 0 ]
    ].each do |balance, used, ok, total, after|
      it "balance=#{balance} used=#{used} -> #{ok ? "total #{total}" : 'rejects'}" do
        customer = build_customer(balance: balance)
        order = build_order(customer: customer, used_points: used)

        expect(order.save).to eq(ok)
        expect(customer.reload.point_balance).to eq(after)
        if ok
          expect(order.reload.point_discount_amount).to eq(used)
          expect(order.total_before_points).to eq(1100)
          expect(order.total_amount).to eq(total)
        else
          expect(order.errors[:used_points]).to be_present
          expect(PointTransaction.where(order_number: order.order_number)).to be_empty
        end
      end
    end

    it "上限超過のエラーは注文金額を示す" do
      customer = build_customer(balance: 2000)
      order = build_order(customer: customer, used_points: 1101)

      expect(order.save).to be_falsey
      expect(order.errors[:used_points].join).to include("1100円")
    end

    it "明細が無い・顧客が無い場合は金額上限のエラーは重ねない" do
      customer = build_customer(balance: 100)
      no_lines = Order.new(payment_method: "credit_card", customer: customer, used_points: 10,
                           order_number: "ORD-AMT-NOLINE",
                           recipient_name: "金額太郎",
                           recipient_address: "東京都千代田区1-1-1",
                           delivery_date: Date.current + 7, status: "pending")
      expect(no_lines.save).to be_falsey
      expect(no_lines.errors[:used_points]).to be_empty

      no_customer = build_order(customer: nil, used_points: 10)
      expect(no_customer.save).to be_falsey
      expect(no_customer.errors[:customer]).to be_present
      expect(no_customer.errors[:used_points]).to be_empty
    end

    it "価格未設定の商品を含む注文では使えない（0ptなら登録できる）" do
      customer = build_customer(balance: 100)
      unpriced = products(:one)

      order = build_order(customer: customer, used_points: 1, product: unpriced)
      expect(order.save).to be_falsey
      expect(order.errors[:used_points].join).to include("価格が未設定")
      expect(customer.reload.point_balance).to eq(100)

      unpriced_order = build_order(customer: customer, used_points: 0, product: unpriced)
      expect(unpriced_order.save).to be_truthy
      expect(unpriced_order.total_before_points).to be_nil
      expect(unpriced_order.point_discount_amount).to be_nil
      expect(unpriced_order.total_amount).to be_nil
    end
  end

  describe "クーポン割引後の金額が上限になる" do
    # 税込1,100円 - クーポン500円 = 600円が上限
    [
      [ 600, true, 0 ],
      [ 601, false, nil ]
    ].each do |used, ok, total|
      it "used=#{used} -> #{ok ? "total #{total}" : 'rejects'}" do
        create_fixed_coupon
        customer = build_customer(balance: 2000)
        order = build_order(customer: customer, used_points: used, with_coupon: true)

        expect(order.save).to eq(ok)
        if ok
          expect(order.reload.discount_total).to eq(500)
          expect(order.total_before_points).to eq(600)
          expect(order.point_discount_amount).to eq(600)
          expect(order.total_amount).to eq(total)
          expect(customer.reload.point_balance).to eq(1400)
        else
          expect(order.errors[:used_points].join).to include("600円")
          expect(customer.reload.point_balance).to eq(2000)
        end
      end
    end
  end

  describe "注文編集で合計が負になる変更" do
    it "明細を減らして注文金額が使用ポイントを下回る編集は弾く" do
      customer = build_customer(balance: 2000)
      order = build_order(customer: customer, used_points: 1000, quantity: 1)
      order.save!
      expect(order.total_amount).to eq(100)

      cheap = create_product(code: "PT-AMT-CHEAP", name: "安い商品", category: "食品",
                              weight_grams: 100, packing_type: "small",
                              price: 100, tax_rate: 10)
      expect {
        order.update_with_lines({}, [ { product_variant_id: cheap.id, quantity: 1 } ])
      }.to raise_error(ActiveRecord::RecordInvalid)
      expect(order.errors[:used_points]).to be_present
      # 明細も残高も変わらない
      expect(order.reload.total_amount).to eq(100)
      expect(customer.reload.point_balance).to eq(1000)
    end

    it "上限の範囲内の明細差し替えはできる" do
      customer = build_customer(balance: 2000)
      order = build_order(customer: customer, used_points: 1000, quantity: 1)
      order.save!

      order.update_with_lines({}, [ { product_variant_id: item.id, quantity: 2 } ])

      expect(order.reload.total_before_points).to eq(2200)
      expect(order.total_amount).to eq(1200)
    end
  end

  describe "付与基礎とランク累計はポイント割引後" do
    it "全額ポイント払いの注文は付与0で累計にも数えない" do
      customer = build_customer(balance: 2000)
      order = build_order(customer: customer, used_points: 1100)
      order.save!
      order.update!(status: "shipped")

      Customers::CustomerPoints::Earn.call(order)

      expect(order.reload.earned_points).to eq(0)
      expect(customer.reload.point_balance).to eq(900)
      expect(Customers::CustomerRank.cumulative_amount(customer)).to eq(0)
    end

    it "一部ポイント払いは残額だけが付与基礎と累計になる" do
      customer = build_customer(balance: 2000)
      # 税込2,200円 - 200pt = 2,000円。ランク1の1%で20pt
      order = build_order(customer: customer, used_points: 200, quantity: 2)
      order.save!
      order.update!(status: "shipped")

      Customers::CustomerPoints::Earn.call(order)

      expect(order.reload.total_amount).to eq(2000)
      expect(order.earned_points).to eq(20)
      expect(customer.reload.point_balance).to eq(1820)
      expect(Customers::CustomerRank.cumulative_amount(customer)).to eq(2000)
    end
  end
end
