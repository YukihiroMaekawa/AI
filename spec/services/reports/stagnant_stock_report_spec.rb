# frozen_string_literal: true

require "rails_helper"

RSpec.describe Reports::StagnantStockReport do
  let(:today) { Date.new(2026, 12, 12) }

  # 商品を作り、指定日に出庫済みにしてから、現在庫を指定値に整える
  def shipped_product(code:, shipped_on:, quantity: 10, allocated_quantity: 0,
                      expired_quantity: 0)
    data = create_stocked_product(code: code, quantity: 1_010)
    order = create_packed_order(order_number: "ORD-#{code}", product: data[:product],
                                quantity: 10, warehouse: data[:warehouse],
                                inspect: true)
    box = order.shipment_boxes.first
    Shipping::BoxShipper.new(box).call
    box.update!(shipped_at: shipped_on.in_time_zone)
    data[:stock].update!(quantity: quantity, allocated_quantity: allocated_quantity,
                         expired_quantity: expired_quantity)
    data.merge(box: box)
  end

  def row_for(rows, code)
    rows.find { |row| row.product_variant.sku == code }
  end

  def report(threshold_days: 30)
    described_class.new(threshold_days: threshold_days, today: today)
  end

  it "includes products whose last shipment is at or beyond the threshold" do
    shipped_product(code: "ST-EXACT", shipped_on: today - 30, quantity: 100,
                    allocated_quantity: 10, expired_quantity: 30)
    shipped_product(code: "ST-UNDER", shipped_on: today - 29)

    rows = report.rows

    row = row_for(rows, "ST-EXACT")
    expect(row.total_quantity).to eq(100)
    expect(row.allocatable_quantity).to eq(60)
    expect(row.last_shipped_on).to eq(today - 30)
    expect(row.stagnant_days).to eq(30)
    expect(row_for(rows, "ST-UNDER")).to be_nil
  end

  it "changes the result when the threshold is switched" do
    shipped_product(code: "ST-45", shipped_on: today - 45)

    expect(row_for(report(threshold_days: 30).rows, "ST-45")).to be_present
    expect(row_for(report(threshold_days: 60).rows, "ST-45")).to be_nil
    expect(row_for(report(threshold_days: 90).rows, "ST-45")).to be_nil
  end

  it "judges products without shipments by their registration date" do
    old = create_stocked_product(code: "ST-NEW-OLD", quantity: 10)
    old[:product].update_columns(created_at: (today - 45).in_time_zone)
    create_stocked_product(code: "ST-NEW", quantity: 10)

    rows = report.rows

    row = row_for(rows, "ST-NEW-OLD")
    expect(row.last_shipped_on).to be_nil
    expect(row.stagnant_days).to eq(45)
    expect(row_for(rows, "ST-NEW")).to be_nil
  end

  it "excludes products with no stock" do
    shipped_product(code: "ST-ZERO", shipped_on: today - 100, quantity: 0)

    expect(row_for(report.rows, "ST-ZERO")).to be_nil
  end

  it "uses the most recent shipment as the last shipped date" do
    data = shipped_product(code: "ST-TWICE", shipped_on: today - 100)
    order = create_packed_order(order_number: "ORD-ST-TWICE-B", product: data[:product],
                                quantity: 10, warehouse: data[:warehouse], inspect: true)
    recent_box = order.shipment_boxes.first
    Shipping::BoxShipper.new(recent_box).call
    recent_box.update!(shipped_at: (today - 10).in_time_zone)
    data[:stock].reload.update!(quantity: 10, allocated_quantity: 0)

    expect(row_for(report.rows, "ST-TWICE")).to be_nil
  end

  it "does not change the last shipped date when the box is returned" do
    data = shipped_product(code: "ST-RETURNED", shipped_on: today - 40)
    ShipmentReturn.create!(shipment_box: data[:box],
                           return_reason: return_reasons(:defective))

    row = row_for(report.rows, "ST-RETURNED")

    expect(row.last_shipped_on).to eq(today - 40)
    expect(row.stagnant_days).to eq(40)
  end

  it "sorts by stagnant days descending, then product code" do
    shipped_product(code: "ST-B", shipped_on: today - 50)
    shipped_product(code: "ST-A", shipped_on: today - 50)
    shipped_product(code: "ST-OLDEST", shipped_on: today - 90)

    codes = report.rows.map { |row| row.product_variant.sku }

    expect(codes.index("ST-OLDEST")).to be < codes.index("ST-A")
    expect(codes.index("ST-A")).to be < codes.index("ST-B")
  end

  it "normalizes an unsupported threshold to the default" do
    expect(described_class.new(threshold_days: 45).threshold_days).to eq(30)
    expect(described_class.new(threshold_days: nil).threshold_days).to eq(30)
    expect(described_class.new(threshold_days: "90").threshold_days).to eq(90)
  end
end
