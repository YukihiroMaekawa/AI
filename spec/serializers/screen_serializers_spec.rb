# frozen_string_literal: true

require "rails_helper"

# 画面用シリアライザ群（商品・箱・返品・欠品シミュレーション・
# 箱割り番号・ABC分析）の表示整形。props の形が移行前と変わらないことを担保する。
RSpec.describe "screen serializers" do
  describe ProductSerializer do
    let(:product) do
      Product.new(code: "SER-P-001", name: "商品").tap do |record|
        variant = record.product_variants.build(sales_code: "SER-P-001", sku: "SER-P-001")
        variant.build_product_registry(category: "食品", weight_grams: 100,
                                       packing_type: "small")
      end
    end

    it "base carries variant labels and nil for unset optional fields" do
      variant = ProductSerializer.new(product).base[:variants].first

      expect(variant[:packing_label]).to eq("小箱")
      expect(variant[:volume_rate]).to be_nil
      expect(variant[:default_supplier_label]).to be_nil
    end

    it "form blanks unset optional fields" do
      variant = ProductSerializer.new(product).form[:product_variants_attributes].first
      registry = variant[:product_registry_attributes]

      expect(registry[:volume_rate]).to eq("")
      expect(registry[:low_stock_threshold]).to eq("")
      expect(registry[:default_supplier_id]).to eq("")
      expect(variant[:price]).to eq("")
    end
  end

  describe "ShipmentBoxSerializer and ShipmentReturnSerializer" do
    before do
      product = create_product(code: "SER-B-001", name: "箱商品", category: "テスト",
                                weight_grams: 100, packing_type: "small", volume_rate: 20)
      create_stocked_product(code: product.sku, quantity: 100,
                             shelf: shelves(:a001_001), product: product)
      @order = create_order_with_line(
        order_number: "ORD-SER-B-001", product: product, quantity: 2,
        recipient_name: "テスト", recipient_address: "東京都",
        delivery_date: Date.new(2026, 12, 20), status: "pending"
      )
      Orders::OrderAllocator::Allocate.new(@order, warehouse: warehouses(:main)).call
      Shipping::BoxPacker.new(@order.reload).call
      @box = @order.shipment_boxes.ordered.first
    end

    let(:serializer) { ShipmentBoxSerializer.new(@box) }

    it "summary keeps the order number and hides the tracking link before shipping" do
      summary = serializer.summary

      expect(summary[:order_number]).to eq("ORD-SER-B-001")
      expect(summary[:order_numbers_label]).to eq("ORD-SER-B-001")
      expect(summary[:tracking_url]).to be_nil # 箱割り済みでは追跡リンクを出さない
      expect(summary[:returned]).to eq(false)
    end

    it "detail shows the stock after shipping the box quantity" do
      detail = serializer.detail

      expect(detail[:lines].first[:stock_after]).to eq(detail[:lines].first[:stock_before] - 2)
    end

    it "slip carries the box id and a QR code per line" do
      slip = serializer.slip

      expect(slip[:box_id]).to eq(@box.id)
      expect(slip[:lines].first[:qr_svg]).to be_present
    end

    it "inspection starts uncompleted with uninspected lines" do
      inspection = serializer.inspection

      expect(inspection[:completed]).to eq(false)
      expect(inspection[:lines].first[:inspected]).to eq(false)
    end

    it "packing_row lists the member order numbers without consolidation" do
      packing_row = serializer.packing_row

      expect(packing_row[:order_numbers]).to eq([ "ORD-SER-B-001" ])
      expect(packing_row[:consolidated]).to eq(false)
    end

    it "return_box carries the recipient and product labels" do
      return_box = serializer.return_box

      expect(return_box[:recipient_name]).to eq("テスト")
      expect(return_box[:lines].first[:product_label]).to be_present
    end

    it "return history carries the reason label and action flags" do
      @box.update!(status: "shipped", shipped_at: Time.current)
      record = ShipmentReturn.create!(shipment_box: @box, return_reason: return_reasons(:defective))

      base = ShipmentReturnSerializer.new(record).base
      expect(base[:reason_label]).to eq(record.return_reason.label)
      expect(base[:restocked_at]).to be_nil
      expect(base[:restockable]).to eq(record.restockable?)
      expect(base[:cancellable]).to eq(record.cancellable?)
    end
  end

  describe ShortageSimulationSerializer do
    it "run and result keep labels and iso8601 dates" do
      batch = BatchRun.create!(kind: "shortage_simulation", total_count: 1)
      run = ShortageSimulationRun.create!(
        batch_run: batch, trigger: "manual", executed_at: Time.current,
        orders_count: 1, allocatable_count: 0, inbound_covered_count: 0, shortage_count: 1
      )
      result = run.results.create!(
        order_number: "ORD-SER-SIM", delivery_date: Date.new(2026, 12, 20),
        status: "shortage", shortages: []
      )

      expect(ShortageSimulationSerializer.run(run)[:trigger_label]).to eq(run.trigger_label)
      serialized = ShortageSimulationSerializer.result(result)
      expect(serialized[:delivery_date]).to eq("2026-12-20")
      expect(serialized[:available_date]).to be_nil
      expect(serialized[:status_label]).to eq(result.status_label)
    end
  end

  describe PackingRunSerializer do
    it "summary exposes export flags and picking carries the total quantity" do
      run = PackingRun.create!

      summary = PackingRunSerializer.new(run).summary
      expect(summary[:exported]).to eq(false)
      expect(summary[:exportable]).to eq(true)
      expect(summary[:exported_at]).to be_nil

      picking = PackingRunSerializer.new(run).picking(42)
      expect(picking[:total_quantity]).to eq(42)
      expect(picking[:boxes_count]).to eq(0)
    end
  end

  describe AbcAnalysisSerializer do
    it "row carries classification, suggestion and storages" do
      report = Reports::AbcAnalysis.new(period_days: 90)
      row = report.rows.find { |entry| entry.product_variant == product_variants(:one) } || report.rows.first
      skip "ABC rows are empty in fixtures" if row.nil?

      serialized = AbcAnalysisSerializer.row(row)
      expect(serialized[:sku]).to eq(row.product_variant.sku)
      expect(serialized[:classification]).to eq(row.classification)
      expect(serialized[:storages].size).to eq(row.storages.size)
    end
  end
end
