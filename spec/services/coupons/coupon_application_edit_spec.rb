# frozen_string_literal: true

require "rails_helper"

# クーポンの注文編集と、紐付け・マスターの検証。
# 金額反映の組み合わせ検証は coupon_application_spec.rb。
RSpec.describe "coupon application to orders" do
  include CouponApplicationHelpers

  describe "注文編集" do
    it "明細差し替えで確定済みクーポンを引き継ぎ、割引額を再計算する" do
      create_coupon(discount_type: "percentage", discount_value: 10)
      order = build_order(number: "CPN-ORD-27", quantity: 1)
      order.save!
      expect(order.total_amount).to eq(990)

      order.update_with_lines(
        { recipient_name: "山田太郎" },
        [ { product_variant_id: item.id, quantity: 3 },
          { product_variant_id: coupon_product.id, quantity: 1 } ]
      )

      # 税込3300の10% = 330
      expect(coupon_line(order.reload).coupon_code).to eq("CPN-1")
      expect(order.discount_total).to eq(330)
      expect(order.total_amount).to eq(2970)
    end

    it "クーポン商品を外すと利用済みが解けて、別の注文で使える" do
      create_coupon
      order = build_order(number: "CPN-ORD-28")
      order.save!
      order.update_with_lines({ recipient_name: "山田太郎" },
                              [ { product_variant_id: item.id, quantity: 1 } ])

      expect(build_order(number: "CPN-ORD-29").save).to be(true)
    end

    it "編集で新たにクーポン商品を足すとその時点で確定する" do
      create_coupon
      order = build_order(number: "CPN-ORD-30", with_coupon: false)
      order.save!

      order.update_with_lines(
        { recipient_name: "山田太郎" },
        [ { product_variant_id: item.id, quantity: 2 },
          { product_variant_id: coupon_product.id, quantity: 1 } ]
      )

      expect(coupon_line(order.reload).coupon_code).to eq("CPN-1")
      expect(order.total_amount).to eq(1700)
    end

    it "ステータス遷移では期間が過ぎていても確定済みのまま" do
      coupon = create_coupon(starts_on: today - 1, ends_on: today)
      order = build_order(number: "CPN-ORD-31")
      order.save!
      coupon.update!(ends_on: today - 1)

      expect(order.update(status: "allocated")).to be(true)
      expect(order.reload.total_amount).to eq(1700)
    end
  end

  describe "紐付けとマスターの検証" do
    it "同じ商品に期間が重なるクーポンは紐付けできない" do
      create_coupon(code: "CPN-X", starts_on: today, ends_on: nil)
      overlapping = Coupon.create!(code: "CPN-Y", name: "重なる", discount_type: "fixed",
                                   discount_value: 100, starts_on: today + 10,
                                   all_customers: true)
      link = ProductVariantCoupon.new(product_variant: coupon_product, coupon: overlapping)

      expect(link.valid?).to be(false)
      expect(link.errors[:base].join).to include("期間が重なります")
    end

    it "クーポンフラグの無い商品には紐付けできない" do
      coupon = create_coupon(link: false)
      link = ProductVariantCoupon.new(product_variant: item, coupon: coupon)

      expect(link.valid?).to be(false)
      expect(link.errors[:product_variant].join).to include("クーポンフラグ")
    end

    it "紐付いたまま商品のクーポンフラグは外せない" do
      create_coupon

      expect(coupon_product.product_registry.update(coupon: false)).to be(false)
      expect(coupon_product.product_registry.errors[:coupon].join).to include("外せません")
    end

    it "クーポンの期間変更で紐付け先と重なる場合は止める" do
      create_coupon(code: "CPN-X", starts_on: today - 30, ends_on: today - 1)
      second = create_coupon(code: "CPN-Y", starts_on: today, ends_on: nil)

      expect(second.update(starts_on: today - 10)).to be(false)
      expect(second.errors[:base].join).to include("期間が重なります")
    end

    it "定率は100を超えられない" do
      coupon = Coupon.new(code: "CPN-Z", name: "不正", discount_type: "percentage",
                          discount_value: 101, starts_on: today, all_customers: true)

      expect(coupon.valid?).to be(false)
    end

    it "終了日が開始日より前は登録できない" do
      coupon = Coupon.new(code: "CPN-BAD", name: "不正", discount_type: "fixed",
                          discount_value: 100, starts_on: today, ends_on: today - 1,
                          all_customers: true)

      expect(coupon.valid?).to be(false)
      expect(coupon.errors[:ends_on].join).to include("開始日以降")
    end

    it "期間を変えない更新は紐付けがあっても通る" do
      coupon = create_coupon

      expect(coupon.update(name: "名称だけ変更")).to be(true)
    end

    it "商品が無い紐付けは検証で止める" do
      coupon = create_coupon(link: false)
      link = ProductVariantCoupon.new(coupon: coupon)

      expect(link.valid?).to be(false)
    end

    it "残額が0なら割引額は0" do
      expect(Coupons::DiscountCalculator.amount("fixed", 500, 0)).to eq(0)
      expect(Coupons::DiscountCalculator.amount("percentage", 10, -100)).to eq(0)
    end

    it "顧客が無い注文ではクーポンを確定しない" do
      create_coupon
      order = build_order(number: "CPN-ORD-33")
      order.customer = nil

      expect(order.save).to be(false)
    end
  end

  describe "紐付けとマスターの検証（続き）" do
    it "利用済みクーポンは削除できない" do
      coupon = create_coupon
      build_order(number: "CPN-ORD-32").save!

      expect(coupon.destroy).to be(false)
      expect(coupon.errors[:base].join).to include("削除できません")
    end
  end
end
