# frozen_string_literal: true

require "rails_helper"

RSpec.describe Supplier do
  it "is valid with code, name and address" do
    supplier = Supplier.new(code: "SUP-100", name: "新規仕入先", address: "東京都新宿区1-1")
    expect(supplier).to be_valid
  end

  it "requires code and name, and code must be unique" do
    expect(Supplier.new(name: "名前のみ")).not_to be_valid
    expect(Supplier.new(code: "SUP-100")).not_to be_valid
    expect(Supplier.new(code: suppliers(:sup_one).code, name: "重複")).not_to be_valid
  end

  it "label is code and name" do
    expect(suppliers(:sup_one).label).to eq("SUP-001 仕入先A")
  end

  it "search filters by code and name partially" do
    expect(Supplier.search(code: "001")).to eq([ suppliers(:sup_one) ])
    expect(Supplier.search(name: "仕入先B")).to eq([ suppliers(:sup_two) ])
    expect(Supplier.search).to eq([ suppliers(:sup_one), suppliers(:sup_two) ])
  end

  it "cannot be destroyed while inbound schedules reference it" do
    supplier = suppliers(:sup_one)
    expect(supplier.destroy).to be(false)
    expect(supplier.errors[:base]).to include("入庫予定が存在する仕入先は削除できません")
  end

  it "支払い先は通貨とアドレスで登録し、ネットワークは形式から判定する" do
    supplier = Supplier.create!(code: "SUP-200", name: "支払い先あり")
    tron = supplier.payment_destinations.create!(
      currency: "USDT", address: "TMVQGm1qAQYVdetCeGRRkTWYYrLXuHK2HC"
    )
    solana = supplier.payment_destinations.create!(
      currency: "USDC", address: "FVen3X669xLzsi6N2V91DoiyzHzg1uAgqiT8jZ9nS96Z"
    )
    ethereum = supplier.payment_destinations.create!(
      currency: "USDC", address: "0x7E5F4552091A69125d5DfCb7b8C2659029395Bdf"
    )
    expect([ tron.network, solana.network, ethereum.network ])
      .to eq(%w[tron solana ethereum])
    expect(tron.label).to eq("USDT ・ TMVQ…K2HC")
  end

  it "対応していない通貨とアドレスの組み合わせは登録できない" do
    supplier = Supplier.create!(code: "SUP-200", name: "組み合わせ不正")
    invalid = supplier.payment_destinations.build(
      currency: "USDC", address: "TMVQGm1qAQYVdetCeGRRkTWYYrLXuHK2HC"
    )
    expect(invalid).not_to be_valid
    expect(invalid.errors[:address]).to be_present

    garbage = supplier.payment_destinations.build(currency: "USDT", address: "0x1234")
    expect(garbage).not_to be_valid

    blank = supplier.payment_destinations.build(currency: "USDT", address: "")
    expect(blank).not_to be_valid
    expect(blank.errors[:address]).to be_present
  end

  it "締め日は CLOSING_DAYS の範囲だけ受け付け、既定は末日" do
    expect(Supplier::CLOSING_DAYS).to eq(1..31)
    expect(Supplier::DEFAULT_CLOSING_DAY).to eq(31)
    expect(Supplier.new(code: "SUP-300", name: "締め日0", closing_day: 0)).not_to be_valid
    expect(Supplier.new(code: "SUP-301", name: "締め日32", closing_day: 32)).not_to be_valid
    expect(Supplier.closing_day_options.size).to eq(31)
    expect(Supplier.closing_day_options.last).to eq({ value: "31", label: "末日" })
  end

  it "can be destroyed when no inbound schedule references it" do
    supplier = Supplier.create!(code: "SUP-999", name: "未使用仕入先")
    expect { supplier.destroy }.to change { Supplier.count }.by(-1)
  end
end
