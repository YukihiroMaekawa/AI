# frozen_string_literal: true

require "rails_helper"

# 商品企画 → 商品（名称のみ）→ 商品特性（販売用商品CD・SKU・色・サイズ・販売金額）
# → 商品戸籍（SKU単位属性）。注文は販売用商品CD単位、在庫・入庫・発注はSKU単位。
RSpec.describe "product hierarchy" do
  def build_product_record(plan: nil)
    product = Product.new(code: "0001", name: "洋服", product_plan: plan)
    white100 = product.product_variants.build(sales_code: "0001-1", sku: "1111",
                                              color: "白", size: "100", price: 1000)
    white100.build_product_registry(category: "衣料", weight_grams: 100, packing_type: "small",
                                    volume_rate: 20, hazardous: true)
    white110 = product.product_variants.build(sales_code: "0001-2", sku: "2222",
                                              color: "白", size: "110", price: 1100)
    white110.build_product_registry(category: "衣料", weight_grams: 110, packing_type: "small",
                                    volume_rate: 25, fragile: true)
    product.save!
    product
  end

  describe ProductPlan do
    it "販売期間内だけ sellable" do
      plan = ProductPlan.new(code: "2026SS", name: "2026春物",
                             sales_start_on: Date.current, sales_end_on: Date.current + 7)
      expect(plan.sellable_on?(Date.current - 1)).to be(false)
      expect(plan.sellable_on?(Date.current)).to be(true)
      expect(plan.sellable_on?(Date.current + 7)).to be(true)
      expect(plan.sellable_on?(Date.current + 8)).to be(false)
    end

    it "検索と販売期間ラベル" do
      ProductPlan.create!(code: "2026SS", name: "2026春物",
                          sales_start_on: Date.current, sales_end_on: Date.current + 7)
      ProductPlan.create!(code: "2026AW", name: "2026秋冬")
      expect(ProductPlan.search(code: "SS").pluck(:code)).to eq([ "2026SS" ])
      expect(ProductPlan.search(name: "秋冬").pluck(:code)).to eq([ "2026AW" ])
      expect(ProductPlan.find_by!(code: "2026AW").sales_period_label).to eq("常時")
      expect(ProductPlan.find_by!(code: "2026SS").sales_period_label).to include("〜")
      expect(ProductPlan.new(sales_end_on: Date.current).sales_period_label).to include("開始日なし")
      expect(ProductPlan.new(sales_start_on: Date.current).sales_period_label).to include("終了日なし")
    end

    it "期間未設定は常時販売可で、終了日が開始日より前は不可" do
      expect(ProductPlan.new(code: "A", name: "a").sellable_on?).to be(true)
      plan = ProductPlan.new(code: "B", name: "b",
                             sales_start_on: Date.current, sales_end_on: Date.current - 1)
      expect(plan.valid?).to be(false)
      expect(plan.errors[:sales_end_on]).to be_present
    end
  end

  describe "商品・商品特性・商品戸籍" do
    it "色×サイズごとに販売用商品CD・SKU・販売金額と戸籍を持つ" do
      product = build_product_record
      variants = product.product_variants.order(:sales_code)

      expect(product.name).to eq("洋服")
      expect(variants.map { |v| [ v.sales_code, v.sku, v.color, v.size, v.price ] }).to eq([
        [ "0001-1", "1111", "白", "100", 1000 ],
        [ "0001-2", "2222", "白", "110", 1100 ]
      ])
      expect(variants.first.product_registry.hazardous).to be(true)
      expect(variants.first.product_registry.volume_rate).to eq(20)
      expect(variants.second.product_registry.fragile).to be(true)
      expect(variants.second.product_registry.volume_rate).to eq(25)
    end

    it "商品削除で特性と戸籍も消え、企画は商品がある間削除できない" do
      plan = ProductPlan.create!(code: "2026SS", name: "2026春物")
      product = build_product_record(plan: plan)
      expect(plan.destroy).to be(false)
      expect { product.destroy! }
        .to change { ProductVariant.count }.by(-2)
        .and change { ProductRegistry.count }.by(-2)
      expect(plan.destroy).to be_truthy
    end

    it "検索は商品コード・販売用商品CD・SKU・カテゴリ・取扱フラグを引く" do
      build_product_record
      expect(Product.search(code: "0001-2").pluck(:code)).to eq([ "0001" ])
      expect(Product.search(code: "1111").pluck(:code)).to eq([ "0001" ])
      expect(Product.search(category: "衣料").pluck(:code)).to eq([ "0001" ])
      expect(Product.search(hazardous: "1").pluck(:code)).to eq([ "0001" ])
      expect(Product.search(fragile: "1").pluck(:code)).to eq([ "0001" ])
      expect(Product.search(coupon: "1")).to be_empty
    end

    it "表示名は注文側が販売用商品CD、在庫側がSKUを使う" do
      variant = create_product_with_distinct_codes(code: "0001", sales_code: "0001-1",
                                                   sku: "1111", name: "洋服",
                                                   color: "白", size: "100")

      expect(variant.label).to eq("0001-1 洋服 白 100")
      expect(variant.sku_label).to eq("1111 洋服 白 100")
      expect(ProductVariant.sales_options.map { |o| o[:label] }).to include("0001-1 洋服 白 100")
      expect(ProductVariant.sku_options.map { |o| o[:label] }).to include("1111 洋服 白 100")
    end
  end

  describe "販売期間外の注文登録" do
    it "期間外の企画の商品は注文明細を作れない" do
      plan = ProductPlan.create!(code: "2025AW", name: "2025秋冬",
                                 sales_end_on: Date.current - 1)
      product = build_product_record(plan: plan)
      variant = product.product_variants.first
      expect(product.orderable_on?).to be(false)
      expect(variant.orderable_on?).to be(false)

      order = Order.new(payment_method: "credit_card", order_number: "ORD-1", customer: customers(:cus_one),
                        recipient_name: "受取人", recipient_address: "住所",
                        delivery_date: Date.current + 1)
      line = order.order_lines.build(product_variant: variant, quantity: 1)
      expect(line.valid?).to be(false)
      expect(line.errors[:product_variant].join).to include("販売期間外")
    end

    it "期間内・企画未設定の商品は注文できる" do
      plan = ProductPlan.create!(code: "2026SS", name: "2026春物",
                                 sales_start_on: Date.current - 1,
                                 sales_end_on: Date.current + 1)
      expect(build_product_record(plan: plan).orderable_on?).to be(true)
      expect(create_product(code: "0002", name: "通常").product.orderable_on?).to be(true)
    end
  end
end
