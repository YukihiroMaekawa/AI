# frozen_string_literal: true

require "rails_helper"

# クーポン設定の組み合わせ検証（お金のためC2: 実DBの状態で確認する）。
# 定額/定率 × 期間（開始前・期間内・終了・無期限）× 対象顧客
# （全顧客・選択・対象外）× 利用済み の組み合わせと、金額反映を確認する。
RSpec.describe "coupon application to orders" do
  let(:today) { Time.zone.today }
  let(:customer) { customers(:cus_one) }
  let(:other_customer) { customers(:cus_two) }
  let(:item) do
    Product.create!(code: "CPN-ITEM", name: "通常商品", category: "食品",
                    weight_grams: 100, packing_type: "small", price: 1000, tax_rate: 10)
  end
  let(:coupon_product) do
    Product.create!(code: "CPN-PRODUCT", name: "クーポン商品", category: "クーポン",
                    weight_grams: 1, packing_type: "small", price: 0, tax_rate: 10,
                    coupon: true)
  end

  def create_coupon(code: "CPN-1", discount_type: "fixed", discount_value: 500,
                    starts_on: today - 1, ends_on: nil, all_customers: true,
                    target_customers: [], link: true)
    coupon = Coupon.create!(code: code, name: "テストクーポン",
                            discount_type: discount_type, discount_value: discount_value,
                            starts_on: starts_on, ends_on: ends_on,
                            all_customers: all_customers)
    target_customers.each do |target|
      CouponCustomer.create!(coupon: coupon, customer: target)
    end
    ProductCoupon.create!(product: coupon_product, coupon: coupon) if link
    coupon
  end

  def build_order(number:, customer: self.customer, quantity: 2, coupon_quantity: 1,
                  with_coupon: true, status: "pending")
    order = Order.new(order_number: number, customer: customer,
                      recipient_name: "山田太郎", recipient_address: "東京都千代田区1-1-1",
                      delivery_date: today + 7, status: status)
    lines = [ { product_id: item.id, quantity: quantity } ]
    lines << { product_id: coupon_product.id, quantity: coupon_quantity } if with_coupon
    order.build_lines(lines)
    order
  end

  def coupon_line(order)
    order.order_lines.find { |line| line.product_id == coupon_product.id }
  end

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
      another = Product.create!(code: "CPN-PRODUCT-2", name: "クーポン商品2",
                                category: "クーポン", weight_grams: 1,
                                packing_type: "small", price: 0, tax_rate: 10, coupon: true)
      ProductCoupon.create!(product: another, coupon: coupon)
      order = Order.new(order_number: "CPN-ORD-25", customer: customer,
                        recipient_name: "山田太郎", recipient_address: "東京都千代田区1-1-1",
                        delivery_date: today + 7)
      order.build_lines([ { product_id: item.id, quantity: 2 },
                          { product_id: coupon_product.id, quantity: 1 },
                          { product_id: another.id, quantity: 1 } ])

      expect(order.save).to be(false)
      expect(order.errors[:order_lines].join).to include("1顧客あたり1回まで")
    end

    it "異なるクーポンは同じ注文で併用でき、残額に順に適用する" do
      create_coupon(code: "CPN-A", discount_type: "percentage", discount_value: 10)
      second_product = Product.create!(code: "CPN-PRODUCT-3", name: "クーポン商品3",
                                       category: "クーポン", weight_grams: 1,
                                       packing_type: "small", price: 0, tax_rate: 10,
                                       coupon: true)
      second = Coupon.create!(code: "CPN-B", name: "定額", discount_type: "fixed",
                              discount_value: 200, starts_on: today - 1, all_customers: true)
      ProductCoupon.create!(product: second_product, coupon: second)
      order = Order.new(order_number: "CPN-ORD-26", customer: customer,
                        recipient_name: "山田太郎", recipient_address: "東京都千代田区1-1-1",
                        delivery_date: today + 7)
      order.build_lines([ { product_id: item.id, quantity: 2 },
                          { product_id: coupon_product.id, quantity: 1 },
                          { product_id: second_product.id, quantity: 1 } ])

      expect(order.save).to be(true)
      # 税込2200 → 10%引き220 → 定額200引き → 合計1780
      expect(order.discount_total).to eq(420)
      expect(order.total_amount).to eq(1780)
    end
  end

  describe "注文編集" do
    it "明細差し替えで確定済みクーポンを引き継ぎ、割引額を再計算する" do
      create_coupon(discount_type: "percentage", discount_value: 10)
      order = build_order(number: "CPN-ORD-27", quantity: 1)
      order.save!
      expect(order.total_amount).to eq(990)

      order.update_with_lines(
        { recipient_name: "山田太郎" },
        [ { product_id: item.id, quantity: 3 },
          { product_id: coupon_product.id, quantity: 1 } ]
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
                              [ { product_id: item.id, quantity: 1 } ])

      expect(build_order(number: "CPN-ORD-29").save).to be(true)
    end

    it "編集で新たにクーポン商品を足すとその時点で確定する" do
      create_coupon
      order = build_order(number: "CPN-ORD-30", with_coupon: false)
      order.save!

      order.update_with_lines(
        { recipient_name: "山田太郎" },
        [ { product_id: item.id, quantity: 2 },
          { product_id: coupon_product.id, quantity: 1 } ]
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
      link = ProductCoupon.new(product: coupon_product, coupon: overlapping)

      expect(link.valid?).to be(false)
      expect(link.errors[:base].join).to include("期間が重なります")
    end

    it "クーポンフラグの無い商品には紐付けできない" do
      coupon = create_coupon(link: false)
      link = ProductCoupon.new(product: item, coupon: coupon)

      expect(link.valid?).to be(false)
      expect(link.errors[:product].join).to include("クーポンフラグ")
    end

    it "紐付いたまま商品のクーポンフラグは外せない" do
      create_coupon

      expect(coupon_product.update(coupon: false)).to be(false)
      expect(coupon_product.errors[:coupon].join).to include("外せません")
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
      link = ProductCoupon.new(coupon: coupon)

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

  describe "表示ラベルと検索" do
    context "状態・期間・割引のラベル" do
      let(:future) do
        create_coupon(code: "CPN-FUTURE", starts_on: today + 1, ends_on: today + 10,
                      link: false)
      end
      let(:ended) do
        create_coupon(code: "CPN-ENDED", starts_on: today - 10, ends_on: today - 1,
                      link: false)
      end
      let(:active) do
        create_coupon(code: "CPN-ACTIVE", discount_type: "percentage",
                      discount_value: 10, link: false)
      end

      it "開始前・終了・利用可能の状態ラベルを返す" do
        expect(future.status_label).to eq("開始前")
        expect(ended.status_label).to eq("終了")
        expect(active.status_label).to eq("利用可能")
      end

      it "期間ラベルは終了日があれば範囲、無ければ無期限と返す" do
        expect(future.period_label).to eq("#{(today + 1).iso8601} 〜 #{(today + 10).iso8601}")
        expect(active.period_label).to include("無期限")
      end

      it "割引ラベルを返し、顧客が無い場合は対象外・未利用とする" do
        expect(active.discount_label).to eq("10%引き")
        expect(active.eligible_customer?(nil)).to be(false)
        expect(active.used_by?(nil)).to be(false)
      end
    end

    it "番号と名称で検索できる" do
      create_coupon(code: "CPN-SEARCH", link: false)
      create_coupon(code: "CPN-OTHER", link: false)

      expect(Coupon.search(code: "SEARCH").map(&:code)).to eq([ "CPN-SEARCH" ])
      expect(Coupon.search(name: "テスト").count).to eq(2)
      expect(Coupon.search.count).to eq(2)
    end

    it "シリアライザーが対象と期間の表示を返す" do
      no_target = create_coupon(code: "CPN-NONE", all_customers: false, link: false)
      with_end = create_coupon(code: "CPN-END", ends_on: today + 5, link: false)

      expect(CouponSerializer.new(no_target).base[:target_label]).to eq("対象顧客なし")
      expect(CouponSerializer.new(with_end).form[:ends_on]).to eq((today + 5).iso8601)
      expect(CouponSerializer.new(no_target).form[:ends_on]).to eq("")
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
