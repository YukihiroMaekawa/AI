# frozen_string_literal: true

require "rails_helper"

# 注文の金額計算と単価スナップショットのスペック。
# お金を扱うため、税率（10%／8%）×端数×価格未設定×価格改定の
# 組み合わせを網羅する（C2）。税額の端数処理は発注と同じ
# TaxCalculator（税率ごとに合計してから1円未満切り捨て）。
RSpec.describe "Order amounts" do
  def priced_product(code:, price:, tax_rate: 10)
    create_product(code: code, price: price, tax_rate: tax_rate)
  end

  def order_with(lines, order_number: "ORD-AMT-#{SecureRandom.hex(3).upcase}")
    order = Order.new(payment_method: "credit_card", order_number: order_number, customer: customers(:cus_one),
                      recipient_name: "テスト太郎",
                      recipient_address: "東京都千代田区1-1-1",
                      delivery_date: Date.new(2026, 12, 20), status: "pending")
    lines.each { |product, quantity| order.order_lines.build(product_variant: product_variant_of(product), quantity: quantity) }
    order.save!
    order
  end

  describe "金額・税額計算" do
    it "単一税率10%: 小計・税額・合計（税込）" do
      order = order_with([ [ priced_product(code: "SKU-P1", price: 1000), 3 ] ])

      expect(order.priced?).to be(true)
      expect(order.subtotal).to eq(3000)
      expect(order.tax_breakdown).to eq(
        [ { tax_rate: 10, taxable_amount: 3000, tax_amount: 300 } ]
      )
      expect(order.tax_total).to eq(300)
      expect(order.total_amount).to eq(3300)
    end

    it "単一税率8%（軽減税率）" do
      order = order_with([ [ priced_product(code: "SKU-P2", price: 1000, tax_rate: 8), 2 ] ])

      expect(order.subtotal).to eq(2000)
      expect(order.tax_total).to eq(160)
      expect(order.total_amount).to eq(2160)
    end

    it "税率混在（10%と8%）: 税率ごとに内訳を出し、高い税率から並ぶ" do
      order = order_with([
        [ priced_product(code: "SKU-P3", price: 1000, tax_rate: 8), 1 ],
        [ priced_product(code: "SKU-P4", price: 500, tax_rate: 10), 2 ]
      ])

      expect(order.subtotal).to eq(2000)
      expect(order.tax_breakdown).to eq([
        { tax_rate: 10, taxable_amount: 1000, tax_amount: 100 },
        { tax_rate: 8, taxable_amount: 1000, tax_amount: 80 }
      ])
      expect(order.tax_total).to eq(180)
      expect(order.total_amount).to eq(2180)
    end

    it "端数は税率ごとに1回だけ切り捨てる（明細ごとの切り捨てはしない）" do
      # 明細ごとに切り捨てると 15円×10%→1円 が2件で2円だが、
      # 税率ごとに合計してから切り捨てると 30円×10%→3円になる
      order = order_with([
        [ priced_product(code: "SKU-P5", price: 15), 1 ],
        [ priced_product(code: "SKU-P6", price: 15), 1 ]
      ])

      expect(order.tax_breakdown).to eq(
        [ { tax_rate: 10, taxable_amount: 30, tax_amount: 3 } ]
      )
      expect(order.total_amount).to eq(33)
    end

    it "8%の端数切り捨て: 99円×8%=7.92円→7円" do
      order = order_with([ [ priced_product(code: "SKU-P7", price: 99, tax_rate: 8), 1 ] ])

      expect(order.tax_total).to eq(7)
      expect(order.total_amount).to eq(106)
    end

    it "価格0円の商品は金額確定として0円で計算する" do
      order = order_with([
        [ priced_product(code: "SKU-P8", price: 0), 5 ],
        [ priced_product(code: "SKU-P9", price: 200, tax_rate: 8), 1 ]
      ])

      expect(order.priced?).to be(true)
      expect(order.subtotal).to eq(200)
      expect(order.total_amount).to eq(216)
    end

    it "明細金額は数量×単価スナップショット" do
      order = order_with([ [ priced_product(code: "SKU-P10", price: 250), 4 ] ])

      line = order.order_lines.first
      expect(line.unit_price).to eq(250)
      expect(line.tax_rate).to eq(10)
      expect(line.amount).to eq(1000)
    end
  end

  describe "価格未設定の扱い" do
    it "価格未設定の商品だけの注文は金額未確定（nil）で、0円と区別する" do
      order = order_with([ [ create_product(code: "SKU-NP1"), 2 ] ])

      expect(order.priced?).to be(false)
      expect(order.subtotal).to be_nil
      expect(order.tax_breakdown).to eq([])
      expect(order.tax_total).to be_nil
      expect(order.total_amount).to be_nil
      expect(order.order_lines.first.unit_price).to be_nil
      expect(order.order_lines.first.amount).to be_nil
    end

    it "価格ありと価格未設定が混在する注文も金額未確定になる" do
      order = order_with([
        [ priced_product(code: "SKU-P11", price: 1000), 1 ],
        [ create_product(code: "SKU-NP2"), 1 ]
      ])

      expect(order.priced?).to be(false)
      expect(order.total_amount).to be_nil
    end

    it "後から商品価格を設定しても既存注文の金額は変わらない" do
      product = create_product(code: "SKU-NP3")
      order = order_with([ [ product, 1 ] ])

      product.update!(price: 1000)

      expect(order.reload.total_amount).to be_nil
    end
  end

  describe "単価スナップショット" do
    it "価格改定しても既存注文の金額は変わらない" do
      product = priced_product(code: "SKU-P12", price: 1000)
      order = order_with([ [ product, 2 ] ])

      product.update!(price: 2000, tax_rate: 8)

      expect(order.reload.total_amount).to eq(2200)
      expect(order.order_lines.first.unit_price).to eq(1000)
      expect(order.order_lines.first.tax_rate).to eq(10)
    end

    it "価格改定後の新規注文は新しい価格で計算する" do
      product = priced_product(code: "SKU-P13", price: 1000)
      product.update!(price: 2000)

      order = order_with([ [ product, 1 ] ])

      expect(order.total_amount).to eq(2200)
    end

    it "注文編集で明細を作り直しても既存商品の単価は引き継がれる" do
      product = priced_product(code: "SKU-P14", price: 1000)
      order = order_with([ [ product, 1 ] ])
      product.update!(price: 2000)

      order.update_with_lines({}, [ { product_variant_id: product.id, quantity: 3 } ])

      expect(order.reload.order_lines.first.unit_price).to eq(1000)
      expect(order.total_amount).to eq(3300)
    end

    it "注文編集で追加した商品はその時点の価格が写る" do
      existing = priced_product(code: "SKU-P15", price: 1000)
      added = priced_product(code: "SKU-P16", price: 500, tax_rate: 8)
      order = order_with([ [ existing, 1 ] ])

      order.update_with_lines({}, [
        { product_variant_id: existing.id, quantity: 1 },
        { product_variant_id: added.id, quantity: 2 }
      ])

      added_line = order.reload.order_lines.find_by(product_variant: added)
      expect(added_line.unit_price).to eq(500)
      expect(added_line.tax_rate).to eq(8)
      expect(order.total_amount).to eq(1100 + 1080)
    end

    it "価格未設定だった明細は、価格設定後の注文編集で金額が確定する" do
      product = create_product(code: "SKU-NP4")
      order = order_with([ [ product, 2 ] ])
      product.update!(price: 1000)

      order.update_with_lines({}, [ { product_variant_id: product.id, quantity: 2 } ])

      expect(order.reload.total_amount).to eq(2200)
    end
  end

  describe "販売金額の検証" do
    it "価格は0以上の整数のみ、未設定は可" do
      expect(build_product(price: nil).valid?).to be(true)
      expect(build_product(price: 0).valid?).to be(true)
      expect(build_product(price: -1).valid?).to be(false)
      expect(build_product(price: 100.5).valid?).to be(false)
    end

    it "税率は10%か8%のみで必須" do
      expect(build_product(tax_rate: 10).valid?).to be(true)
      expect(build_product(tax_rate: 8).valid?).to be(true)
      expect(build_product(tax_rate: 5).valid?).to be(false)
      expect(build_product(tax_rate: nil).valid?).to be(false)
    end

    it "税率の既定値は10%" do
      expect(ProductVariant.new.tax_rate).to eq(10)
    end

    def build_product(**attrs)
      code = "SKU-V-#{SecureRandom.hex(2).upcase}"
      product = Product.new(code: code, name: "検証商品")
      variant = product.product_variants.build({ sales_code: code, sku: code }.merge(attrs))
      variant.build_product_registry(category: "テスト", weight_grams: 100, packing_type: "small")
      variant
    end
  end
end
