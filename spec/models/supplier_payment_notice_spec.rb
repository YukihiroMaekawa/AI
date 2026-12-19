# frozen_string_literal: true

require "rails_helper"

RSpec.describe SupplierPaymentNotice do
  def create_notice(supplier:, period_to:, status: "issued")
    described_class.create!(
      supplier: supplier, supplier_code: supplier.code, supplier_name: supplier.name,
      closing_day: 31, period_from: period_to.beginning_of_month, period_to: period_to,
      issued_at: Time.zone.now, status: status,
      amount_excluding_tax: 1000, tax_amount: 100, amount_including_tax: 1100
    )
  end

  describe ".filtered" do
    it "filters by closing month, supplier, and status, ignoring invalid values" do
      december = create_notice(supplier: suppliers(:sup_one), period_to: Date.new(2026, 12, 31))
      create_notice(supplier: suppliers(:sup_two), period_to: Date.new(2026, 11, 30),
                    status: "cancelled")

      expect(described_class.filtered(closing_month: "2026-12")).to contain_exactly(december)
      expect(described_class.filtered(supplier_id: suppliers(:sup_one).id))
        .to contain_exactly(december)
      expect(described_class.filtered(status: "issued")).to contain_exactly(december)
      expect(described_class.filtered(closing_month: "not-a-month", status: "unknown").count)
        .to eq(2)
      expect(described_class.filtered.count).to eq(2)
    end
  end

  it "rejects inconsistent amounts and an inverted period" do
    notice = described_class.new(
      supplier_code: "SUP-001", supplier_name: "仕入先A", closing_day: 31,
      period_from: Date.new(2026, 12, 31), period_to: Date.new(2026, 12, 1),
      issued_at: Time.zone.now,
      amount_excluding_tax: 1000, tax_amount: 100, amount_including_tax: 1200
    )

    expect(notice).not_to be_valid
    expect(notice.errors[:amount_including_tax]).to be_present
    expect(notice.errors[:period_to]).to be_present
  end
end
