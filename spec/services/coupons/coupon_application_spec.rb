# frozen_string_literal: true

require "rails_helper"

# クーポン設定の組み合わせ検証（お金のためC2: 実DBの状態で確認する）。
# 定額/定率 × 期間（開始前・期間内・終了・無期限）× 対象顧客
# （全顧客・選択・対象外）× 利用済み の組み合わせと、金額反映を確認する。
# 注文編集・マスター検証は coupon_application_edit_spec.rb、
# 表示ラベル・検索・シリアライザーは coupon_display_spec.rb。
RSpec.describe "coupon application to orders" do
  include CouponApplicationHelpers

  describe "確定と金額反映" do
    context "定額クーポンの注文" do
      let(:order) do
        create_coupon
        build_order(number: "CPN-ORD-1").tap { |built| built.save! }
      end

      it "クーポンの番号・種別・値を明細に確定する" do
        line = coupon_line(order.reload)

        expect(line.coupon_code).to eq("CPN-1")
        expect(line.coupon_discount_type).to eq("fixed")
        expect(line.coupon_discount_value).to eq(500)
        expect(line.coupon_discount_amount).to eq(500)
      end

      it "割引額を税込合計から引く" do
        # 小計2000 + 税200 - 割引500
        expect(order.subtotal).to eq(2000)
        expect(order.tax_total).to eq(200)
        expect(order.discount_total).to eq(500)
        expect(order.total_amount).to eq(1700)
      end
    end

    it "定率クーポンは税込合計に率を掛けて切り捨てる" do
      create_coupon(discount_type: "percentage", discount_value: 10)
      order = build_order(number: "CPN-ORD-2", quantity: 1)

      expect(order.save).to be(true)
      # 税込1100の10% = 110
      expect(coupon_line(order).coupon_discount_amount).to eq(110)
      expect(order.total_amount).to eq(990)
    end

    it "定率の端数は切り捨てる" do
      create_coupon(discount_type: "percentage", discount_value: 15)
      item.update!(price: 999)
      order = build_order(number: "CPN-ORD-3", quantity: 1)

      expect(order.save).to be(true)
      # 税込1098（999+99）の15% = 164.7 → 164
      expect(coupon_line(order).coupon_discount_amount).to eq(164)
      expect(order.total_amount).to eq(934)
    end

    it "割引が税込合計を超えても合計は0円まで" do
      create_coupon(discount_value: 100_000)
      order = build_order(number: "CPN-ORD-4", quantity: 1)

      expect(order.save).to be(true)
      expect(coupon_line(order).coupon_discount_amount).to eq(1100)
      expect(order.total_amount).to eq(0)
    end

    it "クーポン商品の個数が複数でも割引は1回分" do
      create_coupon
      order = build_order(number: "CPN-ORD-5", coupon_quantity: 3)

      expect(order.save).to be(true)
      expect(coupon_line(order).coupon_discount_amount).to eq(500)
    end

    it "クーポン商品が無い注文は割引なしで従来どおり" do
      create_coupon
      order = build_order(number: "CPN-ORD-6", with_coupon: false)

      expect(order.save).to be(true)
      expect(order.discount_total).to eq(0)
      expect(order.total_amount).to eq(2200)
    end

    it "確定後にクーポンを編集しても注文金額は変わらない" do
      coupon = create_coupon
      order = build_order(number: "CPN-ORD-7")
      order.save!

      coupon.update!(discount_value: 900, name: "変更後")

      expect(order.reload.total_amount).to eq(1700)
      expect(coupon_line(order).coupon_discount_amount).to eq(500)
    end

    it "価格未設定の商品を含む注文では使えない" do
      create_coupon
      item.update!(price: nil)
      order = build_order(number: "CPN-ORD-8")

      expect(order.save).to be(false)
      expect(order.errors[:order_lines].join).to include("価格が未設定")
    end

    it "キャンセル済みで登録する注文では使えない" do
      create_coupon
      order = build_order(number: "CPN-ORD-9", status: "cancelled")

      expect(order.save).to be(false)
      expect(order.errors[:order_lines].join).to include("キャンセル済み")
    end
  end

  describe "期間" do
    it "開始日前は適用できるクーポンが無いとして止める" do
      create_coupon(starts_on: today + 1)
      order = build_order(number: "CPN-ORD-10")

      expect(order.save).to be(false)
      expect(order.errors[:order_lines].join).to include("適用できるクーポンがありません")
    end

    it "終了日を過ぎたら止める" do
      create_coupon(starts_on: today - 10, ends_on: today - 1)
      order = build_order(number: "CPN-ORD-11")

      expect(order.save).to be(false)
      expect(order.errors[:order_lines].join).to include("適用できるクーポンがありません")
    end

    it "開始日・終了日当日は使える" do
      create_coupon(starts_on: today, ends_on: today)
      order = build_order(number: "CPN-ORD-12")

      expect(order.save).to be(true)
    end

    it "無期限（終了日なし）は使える" do
      create_coupon(starts_on: today - 365, ends_on: nil)
      order = build_order(number: "CPN-ORD-13")

      expect(order.save).to be(true)
    end

    it "紐付けが無いクーポン商品は止める" do
      create_coupon(link: false)
      order = build_order(number: "CPN-ORD-14")

      expect(order.save).to be(false)
      expect(order.errors[:order_lines].join).to include("適用できるクーポンがありません")
    end

    it "期間が重ならない複数クーポンは、その時点で有効なものが確定する" do
      create_coupon(code: "CPN-OLD", discount_value: 100,
                    starts_on: today - 30, ends_on: today - 1)
      create_coupon(code: "CPN-NEW", discount_value: 300,
                    starts_on: today, ends_on: nil)
      order = build_order(number: "CPN-ORD-15")

      expect(order.save).to be(true)
      expect(coupon_line(order).coupon_code).to eq("CPN-NEW")
      expect(coupon_line(order).coupon_discount_amount).to eq(300)
    end
  end

  describe "対象顧客と利用済み" do
    it "選択した顧客は使える" do
      create_coupon(all_customers: false, target_customers: [ customer ])
      order = build_order(number: "CPN-ORD-16")

      expect(order.save).to be(true)
    end

    it "選択されていない顧客は適用できない旨を伝えて止める" do
      create_coupon(all_customers: false, target_customers: [ other_customer ])
      order = build_order(number: "CPN-ORD-17")

      expect(order.save).to be(false)
      expect(order.errors[:order_lines].join).to include("この顧客には適用できません")
    end

    it "全顧客対象なら誰でも使える" do
      create_coupon(all_customers: true)
      order = build_order(number: "CPN-ORD-18", customer: other_customer)

      expect(order.save).to be(true)
    end

    it "同じ顧客の2回目は利用済みとして止める" do
      create_coupon
      build_order(number: "CPN-ORD-19").save!
      order = build_order(number: "CPN-ORD-20")

      expect(order.save).to be(false)
      expect(order.errors[:order_lines].join).to include("利用済みです")
    end

    it "別の顧客なら同じクーポンを使える" do
      create_coupon
      build_order(number: "CPN-ORD-21").save!
      order = build_order(number: "CPN-ORD-22", customer: other_customer)

      expect(order.save).to be(true)
    end

    it "注文をキャンセルすると再び使える" do
      create_coupon
      first = build_order(number: "CPN-ORD-23")
      first.save!
      first.cancel!

      order = build_order(number: "CPN-ORD-24")
      expect(order.save).to be(true)
    end

    it "同じ注文に同じクーポンが2明細あると止める" do
      coupon = create_coupon
      another = create_product(code: "CPN-PRODUCT-2", name: "クーポン商品2",
                                category: "クーポン", weight_grams: 1,
                                packing_type: "small", price: 0, tax_rate: 10, coupon: true)
      ProductVariantCoupon.create!(product_variant: another, coupon: coupon)
      order = Order.new(payment_method: "credit_card", order_number: "CPN-ORD-25", customer: customer,
                        recipient_name: "山田太郎", recipient_address: "東京都千代田区1-1-1",
                        delivery_date: today + 7)
      order.build_lines([ { product_variant_id: item.id, quantity: 2 },
                          { product_variant_id: coupon_product.id, quantity: 1 },
                          { product_variant_id: another.id, quantity: 1 } ])

      expect(order.save).to be(false)
      expect(order.errors[:order_lines].join).to include("1顧客あたり1回まで")
    end

    it "異なるクーポンは同じ注文で併用でき、残額に順に適用する" do
      create_coupon(code: "CPN-A", discount_type: "percentage", discount_value: 10)
      second_product = create_product(code: "CPN-PRODUCT-3", name: "クーポン商品3",
                                       category: "クーポン", weight_grams: 1,
                                       packing_type: "small", price: 0, tax_rate: 10,
                                       coupon: true)
      second = Coupon.create!(code: "CPN-B", name: "定額", discount_type: "fixed",
                              discount_value: 200, starts_on: today - 1, all_customers: true)
      ProductVariantCoupon.create!(product_variant: second_product, coupon: second)
      order = Order.new(payment_method: "credit_card", order_number: "CPN-ORD-26", customer: customer,
                        recipient_name: "山田太郎", recipient_address: "東京都千代田区1-1-1",
                        delivery_date: today + 7)
      order.build_lines([ { product_variant_id: item.id, quantity: 2 },
                          { product_variant_id: coupon_product.id, quantity: 1 },
                          { product_variant_id: second_product.id, quantity: 1 } ])

      expect(order.save).to be(true)
      # 税込2200 → 10%引き220 → 定額200引き → 合計1780
      expect(order.discount_total).to eq(420)
      expect(order.total_amount).to eq(1780)
    end
  end
end
