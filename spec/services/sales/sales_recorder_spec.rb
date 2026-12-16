# frozen_string_literal: true

require "rails_helper"

# 売上計上（Sales::SalesRecorder）。お金の処理のため条件の組み合わせ（C2）で検証する:
# 税率混在と端数按分、価格未設定明細の混在、複数箱、まとめ出荷、
# 一部返品・全返品・返品取消・再返品、出荷完了前の返品、二重計上防止。
RSpec.describe Sales::SalesRecorder do
  # 価格付き商品＋在庫を作る。volume_rate を渡すと箱が分かれる
  def build_priced_product(code:, price:, tax_rate: 10, volume_rate: nil)
    product = create_product(code: code, name: "商品#{code}", category: "テスト",
                              weight_grams: 100, packing_type: "small",
                              price: price, tax_rate: tax_rate,
                              volume_rate: volume_rate)
    create_stocked_product(code: code, quantity: 100,
                           shelf: shelves(:a001_001), product: product)
    product
  end

  # 引当→箱割り→検品済みの注文を作る。lines は [[product, quantity], ...]
  def build_packed_order(number:, lines:, **attrs)
    order = create_order_with_lines(order_number: number, lines: lines, **attrs)
    Orders::OrderAllocator::Allocate.new(order, warehouse: warehouses(:main)).call
    Shipping::BoxPacker.new(order.reload).call
    order.allocations.update_all(inspected_at: Time.current)
    order.reload
  end

  def ship(box)
    Shipping::BoxShipper.new(ShipmentBox.find(box.id)).call
  end

  def ship_all(order)
    order.shipment_boxes.each { |box| ship(box) }
    order.reload
  end

  def register_return(box)
    ShipmentReturn.create!(shipment_box: ShipmentBox.find(box.id),
                           return_reason: return_reasons(:defective))
  end

  def sale_records(order)
    SalesRecord.where(order_number: order.order_number, kind: "sale").order(:id)
  end

  def return_records(order)
    SalesRecord.where(order_number: order.order_number, kind: "return").order(:id)
  end

  context "when shipment completes" do
    let(:product) { build_priced_product(code: "SR-1", price: 1000, tax_rate: 10) }
    let(:order) { build_packed_order(number: "ORD-SR-001", lines: [ [ product, 3 ] ]) }

    before do
      travel_to Time.zone.local(2026, 12, 13, 10, 0, 0) do
        ship_all(order)
      end
    end

    it "marks the order shipped and dates the sale on the completion day" do
      expect(order.status).to eq("shipped")
      expect(sale_records(order).sole.sale_date).to eq(Date.new(2026, 12, 13))
    end

    it "links the sale record to the customer, order, line and product variant" do
      record = sale_records(order).sole

      expect(record.customer).to eq(order.customer)
      expect(record.order).to eq(order)
      expect(record.order_line).to eq(order.order_lines.sole)
      expect(record.product_variant).to eq(product)
    end

    it "snapshots the product code, name, quantity, price and tax rate" do
      record = sale_records(order).sole

      expect(record.product_code).to eq("SR-1")
      expect(record.product_name).to eq("商品SR-1")
      expect(record.quantity).to eq(3)
      expect(record.unit_price).to eq(1000)
      expect(record.tax_rate).to eq(10)
    end

    it "records the tax-excluded amount, tax and tax-inclusive amount" do
      record = sale_records(order).sole

      expect(record.amount_excluding_tax).to eq(3000)
      expect(record.tax_amount).to eq(300)
      expect(record.amount_including_tax).to eq(3300)
    end
  end

  it "allocates group tax across lines so line tax sums to the order tax" do
    # 10%明細2件（各105円）: 明細ごとの切り捨ては10+10=20円だが、
    # 税率グループ税額は210円×10%=21円。端数1円は最大金額明細（同額は先頭）へ
    product_a = build_priced_product(code: "SR-2A", price: 105, tax_rate: 10)
    product_b = build_priced_product(code: "SR-2B", price: 105, tax_rate: 10)
    product_c = build_priced_product(code: "SR-2C", price: 108, tax_rate: 8)
    order = build_packed_order(number: "ORD-SR-002",
                               lines: [ [ product_a, 1 ], [ product_b, 1 ], [ product_c, 1 ] ])

    ship_all(order)

    records = sale_records(order).index_by(&:product_code)
    expect(records.fetch("SR-2A").tax_amount).to eq(11)
    expect(records.fetch("SR-2B").tax_amount).to eq(10)
    expect(records.fetch("SR-2C").tax_amount).to eq(8)
    expect(records.values.sum(&:tax_amount)).to eq(order.tax_total)
    expect(records.values.sum(&:amount_including_tax)).to eq(order.total_amount)
  end

  it "records only priced lines when an unpriced line is mixed in" do
    priced = build_priced_product(code: "SR-3A", price: 500, tax_rate: 10)
    unpriced = create_product(code: "SR-3B")
    create_stocked_product(code: "SR-3B", quantity: 100,
                           shelf: shelves(:a001_001), product: unpriced)
    order = build_packed_order(number: "ORD-SR-003",
                               lines: [ [ priced, 2 ], [ unpriced, 5 ] ])

    ship_all(order)

    record = sale_records(order).sole
    expect(record.product_code).to eq("SR-3A")
    expect(record.amount_including_tax).to eq(1100)
  end

  it "records nothing when no line is priced" do
    unpriced = create_product(code: "SR-4")
    create_stocked_product(code: "SR-4", quantity: 100,
                           shelf: shelves(:a001_001), product: unpriced)
    order = build_packed_order(number: "ORD-SR-004", lines: [ [ unpriced, 2 ] ])

    ship_all(order)

    expect(order.status).to eq("shipped")
    expect(SalesRecord.where(order_number: order.order_number)).to be_empty
  end

  it "records only after every box has shipped" do
    product = build_priced_product(code: "SR-5", price: 100, volume_rate: 20)
    order = build_packed_order(number: "ORD-SR-005", lines: [ [ product, 6 ] ])
    first, second = order.shipment_boxes.ordered
    expect(order.shipment_boxes.size).to eq(2)

    ship(first)
    expect(order.reload.status).to eq("partially_shipped")
    expect(sale_records(order)).to be_empty

    ship(second)
    expect(order.reload.status).to eq("shipped")
    expect(sale_records(order).sole.quantity).to eq(6)
  end

  it "does not record twice even if called again" do
    product = build_priced_product(code: "SR-6", price: 1000)
    order = build_packed_order(number: "ORD-SR-006", lines: [ [ product, 1 ] ])
    ship_all(order)

    described_class::RecordSale.call(order)
    order.refresh_status_from_boxes!

    expect(sale_records(order).size).to eq(1)
  end

  it "records nothing for a cancelled order" do
    product = build_priced_product(code: "SR-7", price: 1000)
    order = create_order_with_lines(order_number: "ORD-SR-007", lines: [ [ product, 1 ] ])

    order.cancel!

    expect(SalesRecord.where(order_number: order.order_number)).to be_empty
  end

  context "returns" do
    context "a returned box of a shipped order" do
      # 出荷完了後に1箱返品した状態を作り、[注文, 箱, 返品記録] を返す
      def build_returned
        product = build_priced_product(code: "SR-8", price: 1000, volume_rate: 20)
        order = build_packed_order(number: "ORD-SR-008", lines: [ [ product, 6 ] ])
        ship_all(order)
        first, = order.shipment_boxes.ordered
        record = nil
        travel_to Time.zone.local(2026, 12, 20, 10, 0, 0) do
          record = register_return(first)
        end
        [ order, first, record ]
      end

      it "records a negative sale dated on the return day" do
        order, first, record = build_returned

        expect(order.reload.status).to eq("partially_returned")
        returned = return_records(order).sole
        expect(returned.sale_date).to eq(Date.new(2026, 12, 20))
        expect(returned.shipment_return).to eq(record)
        expect(returned.quantity).to eq(-first.total_quantity)
      end

      it "negates the tax-excluded amount, tax and tax-inclusive amount" do
        order, first, = build_returned

        returned = return_records(order).sole
        expect(returned.amount_excluding_tax).to eq(-first.total_quantity * 1000)
        expect(returned.tax_amount).to eq(-first.total_quantity * 100)
        expect(returned.amount_including_tax).to eq(-first.total_quantity * 1100)
      end

      it "removes the negative sale on return cancellation" do
        order, _first, record = build_returned

        record.destroy!

        expect(order.reload.status).to eq("shipped")
        expect(return_records(order)).to be_empty
      end

      it "records a negative sale again when re-returned after cancellation" do
        order, first, record = build_returned
        record.destroy!

        register_return(first)

        expect(return_records(order).size).to eq(1)
      end
    end

    it "fully offsets the sale including tax when every box is returned" do
      # 単価105円×6個: 税抜630円・税額63円。箱は5個+1個に分かれる。
      # 返品税額は数量按分（5個分52円）＋最終返品で残額（11円）を取り、完全相殺する
      product = build_priced_product(code: "SR-9", price: 105, volume_rate: 20)
      order = build_packed_order(number: "ORD-SR-009", lines: [ [ product, 6 ] ])
      ship_all(order)
      first, second = order.shipment_boxes.ordered
      expect([ first.total_quantity, second.total_quantity ]).to eq([ 5, 1 ])

      register_return(first)
      expect(return_records(order).sole.tax_amount).to eq(-52)

      register_return(second)
      expect(order.reload.status).to eq("fully_returned")
      expect(return_records(order).sum(&:tax_amount)).to eq(-63)
      expect(SalesRecord.where(order_number: order.order_number)
                        .sum(&:amount_including_tax)).to eq(0)
      expect(SalesRecord.where(order_number: order.order_number)
                        .sum(&:quantity)).to eq(0)
    end

    it "records the return together with the sale when returned before completion" do
      product = build_priced_product(code: "SR-10", price: 1000, volume_rate: 20)
      order = build_packed_order(number: "ORD-SR-010", lines: [ [ product, 6 ] ])
      first, second = order.shipment_boxes.ordered

      ship(first)
      register_return(first)
      expect(order.reload.status).to eq("partially_shipped")
      expect(SalesRecord.where(order_number: order.order_number)).to be_empty

      travel_to Time.zone.local(2026, 12, 15, 10, 0, 0) do
        ship(second)
      end

      expect(order.reload.status).to eq("partially_returned")
      sale = sale_records(order).sole
      returned = return_records(order).sole
      expect(sale.sale_date).to eq(Date.new(2026, 12, 15))
      expect(returned.sale_date).to eq(Date.new(2026, 12, 15))
      expect(returned.quantity).to eq(-5)
      expect(sale.amount_including_tax + returned.amount_including_tax).to eq(1100)
    end

    it "does not record a return twice even if called again" do
      product = build_priced_product(code: "SR-11B", price: 1000)
      order = build_packed_order(number: "ORD-SR-011B", lines: [ [ product, 2 ] ])
      ship_all(order)
      record = register_return(order.shipment_boxes.sole)

      described_class::RecordReturn.call(record)

      expect(return_records(order).size).to eq(1)
    end

    it "still records the sale if a returned box has no return record" do
      # 返品記録のない返品済み箱（通常は起きない異常状態）でも計上を落とさない
      product = build_priced_product(code: "SR-11C", price: 1000, volume_rate: 20)
      order = build_packed_order(number: "ORD-SR-011C", lines: [ [ product, 6 ] ])
      first, second = order.shipment_boxes.ordered
      ship(first)
      first.update!(status: "returned")

      ship(second)

      expect(order.reload.status).to eq("partially_returned")
      expect(sale_records(order).sole.quantity).to eq(6)
      expect(return_records(order)).to be_empty
    end

    it "keeps points earned even when the sale is returned" do
      product = build_priced_product(code: "SR-11", price: 10_000)
      order = build_packed_order(number: "ORD-SR-011", lines: [ [ product, 1 ] ])
      ship_all(order)
      earned = order.reload.earned_points
      expect(earned).to be_positive

      register_return(order.shipment_boxes.sole)

      expect(order.reload.earned_points).to eq(earned)
      expect(SalesRecord.where(order_number: order.order_number)
                        .sum(&:amount_including_tax)).to eq(0)
    end
  end

  context "consolidated shipment" do
    it "records sales and returns for every order sharing a box" do
      product = build_priced_product(code: "SR-12", price: 1000)
      order_a = create_allocated_order_with_lines(order_number: "ORD-SR-012A",
                                                  lines: [ [ product, 2 ] ])
      order_b = create_allocated_order_with_lines(order_number: "ORD-SR-012B",
                                                  lines: [ [ product, 3 ] ])
      batch = BatchRun.create!(kind: "box_packing", total_count: 2,
                               input: { order_ids: [ order_a.id, order_b.id ] })
      BoxPackingJob.perform_now(batch.id)
      box = ShipmentBox.sole
      expect(box.consolidated?).to be_truthy
      box.allocations.update_all(inspected_at: Time.current)

      ship(box)

      expect(sale_records(order_a).sole.quantity).to eq(2)
      expect(sale_records(order_b).sole.quantity).to eq(3)

      register_return(box)

      expect(return_records(order_a).sole.quantity).to eq(-2)
      expect(return_records(order_b).sole.quantity).to eq(-3)
      expect(SalesRecord.sum(&:amount_including_tax)).to eq(0)
    end
  end

  it "keeps the recorded sale unchanged because shipped order lines cannot be rebuilt" do
    product = build_priced_product(code: "SR-13", price: 1000)
    order = build_packed_order(number: "ORD-SR-013", lines: [ [ product, 2 ] ])
    ship_all(order)
    record = sale_records(order).sole

    expect {
      order.update_with_lines({}, [ { product_variant_id: product.id, quantity: 9 } ])
    }.to raise_error(ActiveRecord::RecordInvalid)

    record.reload
    expect(record.quantity).to eq(2)
    expect(record.amount_including_tax).to eq(2200)
    expect(record.order_line_id).to eq(order.order_lines.sole.id)
    expect(record.product_code).to eq("SR-13")
  end

  # 商品コード・販売用商品CD・SKU が異なる商品で、売上スナップショットの
  # 3コードが取り違えなく記録されることを固定する。
  it "snapshots distinct product code, sales code and sku" do
    variant = create_product_with_distinct_codes(code: "0001", sales_code: "0001-1", sku: "1111",
                                                 name: "洋服", color: "白", size: "100",
                                                 price: 1000, tax_rate: 10)
    create_stocked_product(code: "0001", quantity: 100,
                           shelf: shelves(:a001_001), product: variant)
    order = build_packed_order(number: "ORD-SR-DIST", lines: [ [ variant, 2 ] ])
    ship_all(order)

    record = sale_records(order).sole
    expect(record.product_code).to eq("0001")
    expect(record.sales_code).to eq("0001-1")
    expect(record.sku).to eq("1111")
    expect(record.color).to eq("白")
    expect(record.size).to eq("100")
  end
end
