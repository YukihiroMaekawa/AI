# frozen_string_literal: true

require "rails_helper"

RSpec.describe Reports::AbcAnalysis do
  # 商品を作り、指定数量を出庫済みにして、現在庫を指定値に整える
  def shipped_product(code:, shipped_quantity:, shipped_at: 1.day.ago, quantity: 10)
    data = create_stocked_product(code: code, quantity: shipped_quantity + 1_000)
    ship!(data, code, shipped_quantity, shipped_at: shipped_at)
    data[:stock].update!(quantity: quantity, allocated_quantity: 0)
    data
  end

  def ship!(data, code, quantity, shipped_at: 1.day.ago)
    order = create_packed_order(order_number: "ORD-#{code}-#{SecureRandom.hex(2)}",
                                product: data[:product], quantity: quantity,
                                warehouse: data[:warehouse], inspect: true)
    box = order.shipment_boxes.first
    Shipping::BoxShipper.new(box).call
    box.update!(shipped_at: shipped_at)
    box
  end

  def row_for(rows, code)
    rows.find { |row| row.product_variant.sku == code }
  end

  context "cumulative share boundaries" do
    # 合計100個: 50個（累計50%）→ 20個（累計ちょうど70%）→ 20個（累計ちょうど90%）→ 10個
    before do
      shipped_product(code: "ABC-A1", shipped_quantity: 50)
      shipped_product(code: "ABC-A2", shipped_quantity: 20)
      shipped_product(code: "ABC-B1", shipped_quantity: 20)
      shipped_product(code: "ABC-C1", shipped_quantity: 10)
    end

    let(:rows) { described_class.new(period_days: 90).rows }

    it "classifies products up to exactly 70 percent cumulative as A" do
      expect(row_for(rows, "ABC-A1").classification).to eq("A")
      expect(row_for(rows, "ABC-A1").cumulative_percent).to eq(50.0)
      # 累計がちょうど70%に達した商品はA、次の商品からB
      expect(row_for(rows, "ABC-A2").classification).to eq("A")
      expect(row_for(rows, "ABC-A2").cumulative_percent).to eq(70.0)
    end

    it "classifies the product reaching 90 percent as B and the rest as C" do
      expect(row_for(rows, "ABC-B1").classification).to eq("B")
      expect(row_for(rows, "ABC-B1").cumulative_percent).to eq(90.0)
      expect(row_for(rows, "ABC-C1").classification).to eq("C")
      expect(row_for(rows, "ABC-C1").share_percent).to eq(10.0)
    end

    it "orders rows by shipped quantity descending" do
      expect(rows.map { |row| row.product_variant.sku }.first(4))
        .to eq(%w[ABC-A1 ABC-A2 ABC-B1 ABC-C1])
    end
  end

  it "puts a product crossing the 70 percent boundary into A" do
    shipped_product(code: "ABC-X1", shipped_quantity: 60)
    shipped_product(code: "ABC-X2", shipped_quantity: 30)
    shipped_product(code: "ABC-X3", shipped_quantity: 10)

    rows = described_class.new(period_days: 90).rows

    expect(row_for(rows, "ABC-X2").classification).to eq("A")
    expect(row_for(rows, "ABC-X2").cumulative_percent).to eq(90.0)
    expect(row_for(rows, "ABC-X3").classification).to eq("C")
  end

  it "marks products without shipments as C with no history" do
    create_stocked_product(code: "ABC-NONE", quantity: 10)

    row = row_for(described_class.new(period_days: 90).rows, "ABC-NONE")

    expect(row.classification).to eq("C")
    expect(row.no_history).to be(true)
    expect(row.net_shipped_quantity).to eq(0)
  end

  it "subtracts returned boxes and respects the period" do
    data = shipped_product(code: "ABC-RET", shipped_quantity: 30)
    data[:stock].update!(quantity: 1_000, allocated_quantity: 0)
    returned_box = ship!(data, "ABC-RET", 30)
    ShipmentReturn.create!(shipment_box: returned_box,
                           return_reason: return_reasons(:defective))
    shipped_product(code: "ABC-OLD", shipped_quantity: 40, shipped_at: 60.days.ago)

    rows30 = described_class.new(period_days: 30).rows
    expect(row_for(rows30, "ABC-RET").shipped_quantity).to eq(60)
    expect(row_for(rows30, "ABC-RET").returned_quantity).to eq(30)
    expect(row_for(rows30, "ABC-RET").net_shipped_quantity).to eq(30)
    expect(row_for(rows30, "ABC-OLD").no_history).to be(true)

    rows90 = described_class.new(period_days: 90).rows
    expect(row_for(rows90, "ABC-OLD").net_shipped_quantity).to eq(40)
  end

  it "normalizes an invalid period to the default 90 days" do
    expect(described_class.new(period_days: 45).period_days).to eq(90)
    expect(described_class.new(period_days: nil).period_days).to eq(90)
    expect(described_class.new(period_days: 180).period_days).to eq(180)
  end

  describe "relocation suggestions" do
    # 優先順位10（近い）・50（中央値）・90（遠い）のロケーションを持つ倉庫
    def warehouse_with_priorities
      warehouse = Warehouse.create!(code: "WH-ABC-#{SecureRandom.hex(2).upcase}", name: "ABC倉庫")
      shelves = [ 10, 50, 90 ].to_h do |priority|
        location = Location.create!(warehouse: warehouse, code: "L#{priority}",
                                    name: "ロケ#{priority}", priority: priority)
        [ priority, Shelf.create!(location: location, code: "001", name: "棚") ]
      end
      [ warehouse, shelves ]
    end

    def stocked_at(code:, shelf:, warehouse:, shipped_quantity:, quantity: 10)
      data = create_stocked_product(code: code, quantity: shipped_quantity + 1_000,
                                    warehouse: warehouse, shelf: shelf)
      ship!(data, code, shipped_quantity) if shipped_quantity.positive?
      data[:stock].update!(quantity: quantity, allocated_quantity: 0)
      data
    end

    it "suggests moving an A product stored far from the shipping exit nearer" do
      warehouse, shelves = warehouse_with_priorities
      stocked_at(code: "ABC-FAR-A", shelf: shelves[90], warehouse: warehouse,
                 shipped_quantity: 100)
      stocked_at(code: "ABC-NEAR-C", shelf: shelves[10], warehouse: warehouse,
                 shipped_quantity: 1)

      rows = described_class.new(period_days: 90).rows

      far_a = row_for(rows, "ABC-FAR-A")
      expect(far_a.classification).to eq("A")
      expect(far_a.suggestion).to eq("near")
      expect(far_a.suggestion_label).to eq("出荷口に近いロケーションへの移動を検討")
      expect(far_a.storages.first.location_priority).to eq(90)
      expect(far_a.storages.first.quantity).to eq(10)

      near_c = row_for(rows, "ABC-NEAR-C")
      expect(near_c.classification).to eq("C")
      expect(near_c.suggestion).to eq("far")
    end

    it "does not suggest for products at the median priority or B products" do
      warehouse, shelves = warehouse_with_priorities
      stocked_at(code: "ABC-MED-A", shelf: shelves[50], warehouse: warehouse,
                 shipped_quantity: 70)
      stocked_at(code: "ABC-FAR-B", shelf: shelves[90], warehouse: warehouse,
                 shipped_quantity: 20)
      stocked_at(code: "ABC-MED-C", shelf: shelves[50], warehouse: warehouse,
                 shipped_quantity: 10)

      rows = described_class.new(period_days: 90).rows

      expect(row_for(rows, "ABC-MED-A").classification).to eq("A")
      expect(row_for(rows, "ABC-MED-A").suggestion).to be_nil
      expect(row_for(rows, "ABC-FAR-B").classification).to eq("B")
      expect(row_for(rows, "ABC-FAR-B").suggestion).to be_nil
      expect(row_for(rows, "ABC-MED-C").classification).to eq("C")
      expect(row_for(rows, "ABC-MED-C").suggestion).to be_nil
    end

    it "does not suggest when all priorities are equal (unset warehouse)" do
      data = shipped_product(code: "ABC-UNSET", shipped_quantity: 100)

      row = row_for(described_class.new(period_days: 90).rows, "ABC-UNSET")

      expect(data[:location].priority).to eq(100)
      expect(row.classification).to eq("A")
      expect(row.suggestion).to be_nil
    end

    it "does not suggest for products without stock" do
      warehouse, shelves = warehouse_with_priorities
      stocked_at(code: "ABC-NOSTOCK", shelf: shelves[90], warehouse: warehouse,
                 shipped_quantity: 100, quantity: 0)

      row = row_for(described_class.new(period_days: 90).rows, "ABC-NOSTOCK")

      expect(row.classification).to eq("A")
      expect(row.storages).to be_empty
      expect(row.suggestion).to be_nil
    end
  end

  # 集計（Reports::NetShipmentTotals）自体の検証は既存の状態検証が担う。
  # ここでは集計結果をスタブし、分類・構成比の整形だけを検証する。
  context "with stubbed shipment totals" do
    def stubbed_analysis(totals_by_code)
      totals = totals_by_code.to_h do |code, pair|
        [ ProductVariant.find_by!(sku: code).id, pair ]
      end
      source = class_double(Reports::NetShipmentTotals)
      allow(source).to receive(:by_product_variant).and_return(totals)
      described_class.new(period_days: 90, shipment_totals_source: source)
    end

    it "classifies and computes shares from the stubbed totals" do
      create_product(code: "ABC-S1")
      create_product(code: "ABC-S2")
      create_product(code: "ABC-S3")

      rows = stubbed_analysis({ "ABC-S1" => [ 80, 10 ], "ABC-S2" => [ 20, 0 ],
                                 "ABC-S3" => [ 10, 0 ] }).rows

      # 純出荷量: S1=70, S2=20, S3=10（合計100）
      expect(row_for(rows, "ABC-S1").net_shipped_quantity).to eq(70)
      expect(row_for(rows, "ABC-S1").classification).to eq("A")
      expect(row_for(rows, "ABC-S1").cumulative_percent).to eq(70.0)
      expect(row_for(rows, "ABC-S2").classification).to eq("B")
      expect(row_for(rows, "ABC-S3").classification).to eq("C")
      expect(row_for(rows, "ABC-S3").share_percent).to eq(10.0)
    end

    it "marks products without stubbed totals as no-history C" do
      create_product(code: "ABC-S4")

      row = row_for(stubbed_analysis({}).rows, "ABC-S4")

      expect(row.classification).to eq("C")
      expect(row.no_history).to be(true)
      expect(row.cumulative_percent).to be_nil
    end
  end
end
