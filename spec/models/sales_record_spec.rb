# frozen_string_literal: true

require "rails_helper"

RSpec.describe SalesRecord do
  def build_record(**attrs)
    described_class.new({
      sale_date: Date.new(2026, 12, 13), kind: "sale",
      customer: customers(:cus_one), order_number: "ORD-SR-MODEL",
      product_code: "SKU-001", product_name: "商品A",
      sales_code: "SKU-001", sku: "SKU-001", color: "白", size: "100",
      quantity: 2, unit_price: 1000, tax_rate: 10,
      amount_excluding_tax: 2000, tax_amount: 200, amount_including_tax: 2200
    }.merge(attrs))
  end

  it "is valid with consistent amounts" do
    expect(build_record).to be_valid
    expect(build_record.kind_label).to eq("売上")
  end

  it "is valid for a return with negative quantity and amounts" do
    record = build_record(kind: "return", quantity: -2,
                          amount_excluding_tax: -2000, tax_amount: -200,
                          amount_including_tax: -2200)
    expect(record).to be_valid
    expect(record.kind_label).to eq("返品")
  end

  it "rejects a sale with negative quantity" do
    expect(build_record(quantity: -1)).not_to be_valid
  end

  it "rejects a return with positive quantity" do
    expect(build_record(kind: "return")).not_to be_valid
  end

  it "rejects inconsistent amounts" do
    record = build_record(amount_including_tax: 2201)
    expect(record).not_to be_valid
    expect(record.errors[:amount_including_tax]).to be_present
  end

  it "rejects an unknown tax rate" do
    expect(build_record(tax_rate: 5)).not_to be_valid
  end

  it "reports presence errors instead of sign/consistency errors when values are nil" do
    record = build_record(quantity: nil, amount_excluding_tax: nil,
                          tax_amount: nil, amount_including_tax: nil)
    expect(record).not_to be_valid
    expect(record.errors[:quantity]).to be_present
    expect(record.errors[:amount_including_tax]).to be_present
  end

  it "prevents destroying a customer that has sales records" do
    build_record.save!

    expect(customers(:cus_one).destroy).to be_falsey
    expect(customers(:cus_one).errors[:base].join).to include("売上データ")
  end
end
