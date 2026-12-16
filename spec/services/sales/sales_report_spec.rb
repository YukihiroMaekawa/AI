# frozen_string_literal: true

require "rails_helper"

# 売上集計（Sales::SalesReport）。期間別（日別／月別）・販売用商品CD別・顧客別の集計と、
# 返品マイナスを含む純額、期間・軸の正規化を検証する。
RSpec.describe Sales::SalesReport do
  def create_record(sale_date:, kind: "sale", customer: customers(:cus_one),
                    product_code: "SKU-001", product_name: "商品A",
                    quantity: 1, unit_price: 1000, tax_rate: 10)
    sign = kind == "return" ? -1 : 1
    amount = quantity * unit_price
    tax = amount * tax_rate / 100
    SalesRecord.create!(
      sale_date: sale_date, kind: kind, customer: customer,
      order_number: "ORD-#{SecureRandom.hex(3).upcase}",
      product_code: product_code, product_name: product_name,
      sales_code: product_code, sku: product_code,
      quantity: sign * quantity, unit_price: unit_price, tax_rate: tax_rate,
      amount_excluding_tax: sign * amount, tax_amount: sign * tax,
      amount_including_tax: sign * (amount + tax)
    )
  end

  before do
    create_record(sale_date: Date.new(2026, 11, 30), quantity: 1) # 期間外
    create_record(sale_date: Date.new(2026, 12, 1), quantity: 2)
    create_record(sale_date: Date.new(2026, 12, 1), kind: "return", quantity: 1)
    create_record(sale_date: Date.new(2026, 12, 2), quantity: 3,
                  product_code: "SKU-002", product_name: "商品B",
                  customer: customers(:cus_two))
    create_record(sale_date: Date.new(2027, 1, 5), quantity: 4)
  end

  it "defaults to the current month and period grouping" do
    report = described_class.new(today: Date.new(2026, 12, 13))

    expect(report.from).to eq(Date.new(2026, 12, 1))
    expect(report.to).to eq(Date.new(2026, 12, 13))
    expect(report.group_by).to eq("period")
    expect(report.granularity).to eq("day")
  end

  it "normalizes invalid grouping, granularity and reversed period" do
    report = described_class.new(from: "2026-12-31", to: "2026-12-01",
                                 group_by: "unknown", granularity: "year")

    expect(report.from).to eq(Date.new(2026, 12, 1))
    expect(report.to).to eq(Date.new(2026, 12, 31))
    expect(report.group_by).to eq("period")
    expect(report.granularity).to eq("day")
  end

  context "grouping by day" do
    let(:report) { described_class.new(from: "2026-12-01", to: "2026-12-31") }

    it "lists one row per day in the period" do
      expect(report.rows.map(&:key)).to eq(%w[2026-12-01 2026-12-02])
      expect(report.rows.first.label).to eq("2026/12/01")
    end

    it "breaks the day down into sale and return amounts" do
      first = report.rows.first

      expect(first.quantity).to eq(1)
      expect(first.sale_amount_including_tax).to eq(2200)
      expect(first.return_amount_including_tax).to eq(-1100)
    end

    it "nets the day amounts excluding tax, tax and including tax" do
      first = report.rows.first

      expect(first.amount_excluding_tax).to eq(1000)
      expect(first.tax_amount).to eq(100)
      expect(first.amount_including_tax).to eq(1100)
    end

    it "totals quantity and amount across the period" do
      expect(report.total.quantity).to eq(4)
      expect(report.total.amount_including_tax).to eq(4400)
    end
  end

  it "groups by month across the year boundary" do
    report = described_class.new(from: "2026-11-01", to: "2027-01-31",
                                 granularity: "month")

    rows = report.rows
    expect(rows.map(&:key)).to eq(%w[2026-11 2026-12 2027-01])
    expect(rows.map(&:label)).to eq(%w[2026年11月 2026年12月 2027年1月])
    expect(rows.map(&:amount_including_tax)).to eq([ 1100, 4400, 4400 ])
  end

  it "groups by product ordered by net amount desc" do
    report = described_class.new(from: "2026-12-01", to: "2026-12-31",
                                 group_by: "product")

    rows = report.rows
    expect(rows.map(&:key)).to eq(%w[SKU-002 SKU-001])
    expect(rows.first.label).to eq("商品B")
    expect(rows.first.sub_label).to eq("SKU-002")
    expect(rows.first.amount_including_tax).to eq(3300)
    expect(rows.last.amount_including_tax).to eq(1100)
  end

  it "groups by customer ordered by net amount desc" do
    report = described_class.new(from: "2026-12-01", to: "2026-12-31",
                                 group_by: "customer")

    rows = report.rows
    expect(rows.map(&:key)).to eq(%w[CUS-002 CUS-001])
    expect(rows.first.label).to eq(customers(:cus_two).name)
    expect(rows.first.sub_label).to eq("CUS-002")
  end

  it "returns zero total and no rows for an empty period" do
    report = described_class.new(from: "2026-10-01", to: "2026-10-31")

    expect(report.rows).to be_empty
    expect(report.total.quantity).to eq(0)
    expect(report.total.amount_including_tax).to eq(0)
  end

  it "counts unpriced lines of shipped orders" do
    before_count = described_class.new.unpriced_line_count
    product = create_product(code: "SR-REPORT-UNPRICED")
    create_stocked_product(code: product.sku, quantity: 10,
                           shelf: shelves(:a001_001), product: product)
    order = create_order_with_lines(order_number: "ORD-SR-REPORT",
                                    lines: [ [ product, 1 ] ])
    Orders::OrderAllocator::Allocate.new(order, warehouse: warehouses(:main)).call
    Shipping::BoxPacker.new(order.reload).call
    order.allocations.update_all(inspected_at: Time.current)
    Shipping::BoxShipper.new(order.shipment_boxes.sole).call

    expect(described_class.new.unpriced_line_count).to eq(before_count + 1)
  end
end
