# frozen_string_literal: true

require "rails_helper"

RSpec.describe Reports::StockDaysReport do
  # 商品を作り、指定数量を出庫済みにしてから、現在庫を指定値に整える
  def shipped_product(code:, shipped_quantity:, shipped_at: 1.day.ago,
                      quantity: 0, allocated_quantity: 0, expired_quantity: 0)
    data = create_stocked_product(code: code, quantity: shipped_quantity + 1_000)
    order = create_packed_order(order_number: "ORD-#{code}", product: data[:product],
                                quantity: shipped_quantity, warehouse: data[:warehouse],
                                inspect: true)
    box = order.shipment_boxes.first
    Shipping::BoxShipper.new(box).call
    box.update!(shipped_at: shipped_at)
    data[:stock].update!(quantity: quantity, allocated_quantity: allocated_quantity,
                         expired_quantity: expired_quantity)
    data.merge(box: box)
  end

  def row_for(rows, code)
    rows.find { |row| row.product_variant.sku == code }
  end

  it "calculates stock days from allocatable quantity and daily shipments" do
    shipped_product(code: "SD-001", shipped_quantity: 60,
                    quantity: 100, allocated_quantity: 10, expired_quantity: 30)

    row = row_for(described_class.new(period_days: 30).rows, "SD-001")

    expect(row.total_quantity).to eq(100)
    expect(row.allocatable_quantity).to eq(60)
    expect(row.net_shipped_quantity).to eq(60)
    expect(row.daily_shipment_quantity).to eq(2.0)
    expect(row.stock_days).to eq(30.0)
    expect(row.warning_level).to eq("normal")
  end

  it "changes the result when the period is switched" do
    shipped_product(code: "SD-002", shipped_quantity: 90, shipped_at: 60.days.ago,
                    quantity: 90)

    row30 = row_for(described_class.new(period_days: 30).rows, "SD-002")
    row90 = row_for(described_class.new(period_days: 90).rows, "SD-002")
    row180 = row_for(described_class.new(period_days: 180).rows, "SD-002")

    expect(row30.warning_level).to eq("no_history")
    expect(row30.stock_days).to be_nil
    expect(row90.daily_shipment_quantity).to eq(1.0)
    expect(row90.stock_days).to eq(90.0)
    expect(row180.daily_shipment_quantity).to eq(0.5)
    expect(row180.stock_days).to eq(180.0)
  end

  it "subtracts returned boxes from shipped quantity" do
    data = shipped_product(code: "SD-003", shipped_quantity: 30, quantity: 30)
    order = create_packed_order(order_number: "ORD-SD-003B", product: data[:product],
                                quantity: 30, warehouse: data[:warehouse], inspect: true)
    returned_box = order.shipment_boxes.first
    Shipping::BoxShipper.new(returned_box).call
    ShipmentReturn.create!(shipment_box: returned_box,
                           return_reason: return_reasons(:defective))
    data[:stock].reload.update!(quantity: 30, allocated_quantity: 0, expired_quantity: 0)

    row = row_for(described_class.new(period_days: 30).rows, "SD-003")

    expect(row.shipped_quantity).to eq(60)
    expect(row.returned_quantity).to eq(30)
    expect(row.net_shipped_quantity).to eq(30)
    expect(row.stock_days).to eq(30.0)
  end

  it "marks products without shipments in the period as no history" do
    create_stocked_product(code: "SD-004", quantity: 10)

    row = row_for(described_class.new(period_days: 30).rows, "SD-004")

    expect(row.stock_days).to be_nil
    expect(row.warning_level).to eq("no_history")
    expect(row.warning_label).to eq("実績なし")
  end

  it "floors allocatable quantity per lot when expired exceeds a lot" do
    data = shipped_product(code: "SD-005", shipped_quantity: 40,
                           quantity: 10, expired_quantity: 20)
    Stock.create!(product_variant: data[:product], shelf: shelves(:a001_002),
                  quantity: 50, allocated_quantity: 10)

    row = row_for(described_class.new(period_days: 30).rows, "SD-005")

    expect(row.total_quantity).to eq(60)
    expect(row.allocatable_quantity).to eq(40)
    expect(row.stock_days).to eq(30.0)
  end

  it "sorts by stock days ascending with no-history products last" do
    shipped_product(code: "SD-LOW", shipped_quantity: 30, quantity: 5)
    shipped_product(code: "SD-MID", shipped_quantity: 30, quantity: 20)
    create_stocked_product(code: "SD-NONE", quantity: 10)

    codes = described_class.new(period_days: 30).rows.map { |row| row.product_variant.sku }

    expect(codes.index("SD-LOW")).to be < codes.index("SD-MID")
    expect(codes.index("SD-MID")).to be < codes.index("SD-NONE")
  end

  it "assigns warning levels at the 7 and 30 day boundaries" do
    shipped_product(code: "SD-CRIT", shipped_quantity: 30, quantity: 6)
    shipped_product(code: "SD-WARN7", shipped_quantity: 30, quantity: 7)
    shipped_product(code: "SD-WARN29", shipped_quantity: 30, quantity: 29)
    shipped_product(code: "SD-NORM", shipped_quantity: 30, quantity: 30)

    rows = described_class.new(period_days: 30).rows

    expect(row_for(rows, "SD-CRIT").warning_level).to eq("critical")
    expect(row_for(rows, "SD-WARN7").warning_level).to eq("warning")
    expect(row_for(rows, "SD-WARN29").warning_level).to eq("warning")
    expect(row_for(rows, "SD-NORM").warning_level).to eq("normal")
    expect(row_for(rows, "SD-CRIT").warning_color).to eq("red")
    expect(row_for(rows, "SD-WARN7").warning_color).to eq("orange")
    expect(row_for(rows, "SD-NORM").warning_color).to eq("teal")
    expect(row_for(rows, "SD-CRIT").has_history?).to be(true)
  end

  it "normalizes an unsupported period to the default" do
    expect(described_class.new(period_days: 45).period_days).to eq(30)
    expect(described_class.new(period_days: nil).period_days).to eq(30)
    expect(described_class.new(period_days: "90").period_days).to eq(90)
  end

  # 集計（Reports::NetShipmentTotals）自体の検証は既存の状態検証が担う。
  # ここでは集計結果をスタブし、在庫日数・警告区分の整形だけを検証する。
  context "with stubbed shipment totals" do
    def stubbed_report(totals_by_code, period_days: 30)
      totals = totals_by_code.to_h do |code, pair|
        [ ProductVariant.find_by!(sku: code).id, pair ]
      end
      source = class_double(Reports::NetShipmentTotals)
      allow(source).to receive(:by_product_variant).and_return(totals)
      described_class.new(period_days: period_days, shipment_totals_source: source)
    end

    it "computes stock days and warning level from the stubbed totals" do
      create_stocked_product(code: "SD-S1", quantity: 60)

      row = row_for(stubbed_report({ "SD-S1" => [ 90, 30 ] }).rows, "SD-S1")

      # 純出荷量60 ÷ 30日 = 2.0/日、引当可能60 ÷ 2.0 = 30日
      expect(row.net_shipped_quantity).to eq(60)
      expect(row.daily_shipment_quantity).to eq(2.0)
      expect(row.stock_days).to eq(30.0)
      expect(row.warning_level).to eq("normal")
      expect(row.warning_label).to eq("30日以上")
    end

    it "judges critical and no-history from the stubbed totals" do
      create_stocked_product(code: "SD-S2", quantity: 5)
      create_stocked_product(code: "SD-S3", quantity: 5)

      rows = stubbed_report({ "SD-S2" => [ 30, 0 ] }).rows

      expect(row_for(rows, "SD-S2").warning_level).to eq("critical")
      expect(row_for(rows, "SD-S3").warning_level).to eq("no_history")
      expect(row_for(rows, "SD-S3").stock_days).to be_nil
    end
  end
end
