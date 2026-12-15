# frozen_string_literal: true

require "rails_helper"

# 商品マスター強化: 商品企画 → 商品 → 商品特性 → 商品戸籍
RSpec.describe "product hierarchy" do
  def build_product_record(**attrs)
    Product.create!({ code: "0001", name: "テスト", category: "衣料",
                      weight_grams: 100, packing_type: "small" }.merge(attrs))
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

  describe "商品特性と商品戸籍の自動用意" do
    it "代表特性（SKU・販売用商品CD・販売金額）と戸籍が作られる" do
      product = build_product_record(price: 1000, color: "赤", size: "M",
                               sales_code: "SALE-0001", hazardous: true)
      variant = product.default_variant
      expect(variant.sku).to eq("0001")
      expect(variant.sales_code).to eq("SALE-0001")
      expect(variant.color).to eq("赤")
      expect(variant.size).to eq("M")
      expect(variant.price).to eq(1000)
      expect(variant.product_registry.hazardous).to be(true)
      expect(product.reload.hazardous).to be(true)
    end

    it "販売用商品CD未指定なら商品コードになり、価格変更は特性へ同期する" do
      product = build_product_record(price: 500)
      expect(product.sales_code).to eq("0001")
      product.update!(price: 800, fragile: true)
      expect(product.reload.default_variant.price).to eq(800)
      expect(product.fragile).to be(true)
      expect(product.handling_labels).to eq([ "割れ物" ])
    end

    it "販売用商品CDの重複は商品のエラーになる" do
      build_product_record(sales_code: "SALE-1")
      duplicate = Product.new(code: "0002", name: "別", category: "衣料",
                              weight_grams: 100, packing_type: "small", sales_code: "SALE-1")
      expect(duplicate.valid?).to be(false)
      expect(duplicate.errors[:sales_code]).to be_present
    end

    it "色・サイズ・販売用商品CDの空指定と両フラグ検索" do
      product = build_product_record(color: "赤", size: "M", hazardous: true, fragile: true)
      expect(Product.search(hazardous: "1", fragile: "1").pluck(:code)).to eq([ "0001" ])
      product.update!(color: "", size: "", sales_code: "")
      expect(product.reload.color).to be_nil
      expect(product.size).to be_nil
      expect(product.sales_code).to eq("0001")
    end

    it "商品削除で特性と戸籍も消え、企画は商品がある間削除できない" do
      plan = ProductPlan.create!(code: "2026SS", name: "2026春物")
      product = build_product_record(product_plan: plan)
      expect(plan.destroy).to be(false)
      expect { product.destroy! }
        .to change { ProductVariant.count }.by(-1)
        .and change { ProductRegistry.count }.by(-1)
      expect(plan.destroy).to be_truthy
    end

    it "取扱フラグ検索は商品戸籍を引く" do
      build_product_record(hazardous: true)
      Product.create!(code: "0002", name: "通常", category: "衣料",
                      weight_grams: 100, packing_type: "small")
      expect(Product.search(hazardous: "1").pluck(:code)).to eq([ "0001" ])
      expect(Product.search(fragile: "1")).to be_empty
    end
  end

  describe "販売期間外の注文登録" do
    it "期間外の企画の商品は注文明細を作れない" do
      plan = ProductPlan.create!(code: "2025AW", name: "2025秋冬",
                                 sales_end_on: Date.current - 1)
      product = build_product_record(product_plan: plan)
      expect(product.orderable_on?).to be(false)

      order = Order.new(order_number: "ORD-1", customer: customers(:cus_one),
                        recipient_name: "受取人", recipient_address: "住所",
                        delivery_date: Date.current + 1)
      line = order.order_lines.build(product: product, quantity: 1)
      expect(line.valid?).to be(false)
      expect(line.errors[:product].join).to include("販売期間外")
    end

    it "期間内・企画未設定の商品は注文できる" do
      plan = ProductPlan.create!(code: "2026SS", name: "2026春物",
                                 sales_start_on: Date.current - 1,
                                 sales_end_on: Date.current + 1)
      expect(build_product_record(product_plan: plan).orderable_on?).to be(true)
      expect(Product.create!(code: "0002", name: "通常", category: "衣料",
                             weight_grams: 100, packing_type: "small").orderable_on?).to be(true)
    end
  end
end
