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

    it "チケット企画はアーティストと発券方式を必須にする" do
      plan = ProductPlan.new(code: "TICKET-PLAN", name: "夏ツアー", sales_type: "ticket")
      expect(plan).not_to be_valid
      expect(plan.errors[:artist]).to be_present
      expect(plan.errors[:sales_unit]).to be_present
      expect(plan.errors[:ticket_issuance_method]).to be_present

      plan.artist = artists(:tour_artist)
      plan.sales_unit = sales_units(:summer_festival_fc)
      plan.ticket_issuance_method = "qr"
      expect(plan).to be_valid
      expect(plan.code).to eq("TOUR-2026-SUMMER-FC")

      standard_plan = ProductPlan.create!(code: "LINKED-PLAN", name: "通常企画")
      create_product(code: "LINKED-PRODUCT", product_plan: standard_plan)
      standard_plan.sales_type = "ticket"
      standard_plan.artist = artists(:tour_artist)
      standard_plan.sales_unit = sales_units(:summer_festival_fc)
      standard_plan.ticket_issuance_method = "qr"
      expect(standard_plan).not_to be_valid
      expect(standard_plan.errors[:sales_type]).to be_present
    end

    it "商品が紐付いた企画は発券方式を変更できない" do
      variant = create_ticket_product(code: "LOCKED-TICKET-PLAN")
      plan = variant.product.product_plan
      plan.ticket_issuance_method = "paper"

      expect(plan).not_to be_valid
      expect(plan.errors[:ticket_issuance_method]).to be_present
    end
  end

  describe "チケット販売" do
    it "チケット特性は販売金額を保持し、物理在庫の候補・属性から除外する" do
      variant = create_ticket_product(code: "TICKET-1", ticket_type: "S席", price: 12_000)
      registry = variant.product_registry

      expect(variant.product.product_plan.artist.name).to eq("テストアーティスト")
      expect(variant.product.venue).to be_present
      expect(variant.price).to eq(12_000)
      expect(variant.variant_label).to eq("S席")
      expect(registry.artist_ticket?).to be(true)
      expect(registry.category).to be_nil
      expect(registry.weight_grams).to be_nil
      expect(registry.packaging_size).to be_nil
      expect(ProductVariant.sales_options.map { |option| option[:id] }).to include(variant.id)
      expect(ProductVariant.sku_options.map { |option| option[:id] }).not_to include(variant.id)
      expect(ProductVariant.inventory_managed).not_to include(variant)
    end

    it "rejects stock, inbound and purchase records and prevents changing a referenced variant" do
      variant = create_ticket_product(code: "TICKET-2")
      stock = Stock.new(product_variant: variant, shelf: shelves(:a001_001), quantity: 1)
      expect(stock).not_to be_valid
      expect(stock.errors[:product_variant]).to be_present

      inbound = InboundScheduleLine.new(
        inbound_schedule: InboundSchedule.new(schedule_number: "INB-TICKET"),
        product_variant: variant, quantity: 1
      )
      expect(inbound).not_to be_valid
      expect(inbound.errors[:product_variant]).to be_present

      purchase_order = PurchaseOrder.new(
        order_number: "PO-TICKET", supplier: suppliers(:sup_one), warehouse: warehouses(:main),
        order_date: Date.current, desired_delivery_date: Date.current + 1
      )
      purchase_line = PurchaseOrderLine.new(
        purchase_order: purchase_order, product_variant: variant,
        quantity: 1, unit_price: 0, tax_rate: 10
      )
      expect(purchase_line).not_to be_valid
      expect(purchase_line.errors[:product_variant]).to be_present

      physical = product_variants(:one).product_registry
      expect(physical.update(artist_ticket: true)).to be(false)
      expect(physical.errors[:artist_ticket]).to be_present
      expect(physical.reload.artist_ticket?).to be(false)
    end

    it "allows ticket orders but excludes them from allocation and packing" do
      variant = create_ticket_product(code: "TICKET-3")
      order = create_order_with_line(order_number: "ORD-TICKET-1", product: variant, quantity: 1)
      expect(order).to be_persisted
      expect(Order.with_inventory_lines).not_to include(order)
      expect {
        Orders::OrderAllocator::Allocate.new(order, warehouse: warehouses(:main)).call
      }.to raise_error(Orders::OrderAllocator::InvalidStatus, /在庫管理対象/)

      order.update_column(:status, "allocated")
      expect {
        Shipping::BoxPacker.new(order).call
      }.to raise_error(Shipping::BoxPacker::InvalidStatus, /在庫管理対象/)
    end

    it "handles paper tickets as stocked items in the normal shipping flow" do
      variant = create_ticket_product(code: "TICKET-PAPER", ticket_issuance_method: "paper")
      Stock.create!(product_variant: variant, shelf: shelves(:a001_001), quantity: 1)
      order = create_order_with_line(order_number: "ORD-TICKET-PAPER", product: variant, quantity: 1)

      expect(variant).to be_ticket_product
      expect(variant).to be_inventory_managed
      expect(order.inventory_managed_lines.map(&:product_variant)).to eq([ variant ])
      expect(order).not_to be_ticket_issuable

      Orders::OrderAllocator::Allocate.new(order, warehouse: warehouses(:main)).call
      Shipping::BoxPacker.new(order).call

      expect(order.reload.status).to eq("packed")
      expect(order.shipment_boxes.flat_map(&:items).map { |item|
        item.allocation.order_line.product_variant
      }).to eq([ variant ])
      box = order.shipment_boxes.first
      box.items.each { |item| item.allocation.update!(inspected_at: Time.current) }
      Shipping::BoxShipper.new(box).call

      expect(order.reload.status).to eq("shipped")
      expect(order).not_to be_tickets_issued
      expect(order).to be_fully_fulfilled
      expect(order.ticket_issuances).to be_empty
    end

    it "fulfills physical lines in mixed orders without allocating or packing ticket lines" do
      ticket = create_ticket_product(code: "TICKET-MIX")
      physical = product_variants(:one)
      order = create_order_with_lines(
        order_number: "ORD-TICKET-MIX", lines: [ [ physical, 1 ], [ ticket, 1 ] ]
      )

      Orders::OrderAllocator::Allocate.new(order, warehouse: warehouses(:main)).call
      expect(order.reload.allocations.map(&:order_line).map(&:product_variant))
        .to eq([ physical ])

      Shipping::BoxPacker.new(order).call
      expect(order.reload.shipment_boxes.flat_map(&:items).map { |item|
        item.allocation.order_line.product_variant
      }).to eq([ physical ])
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
