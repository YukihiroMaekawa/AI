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

  it "USDT支払いアドレスは任意で、入れる場合はTRON形式のみ" do
    expect(Supplier.new(code: "SUP-200", name: "無し")).to be_valid
    expect(Supplier.new(code: "SUP-200", name: "有り",
                        usdt_payment_address: "TMVQGm1qAQYVdetCeGRRkTWYYrLXuHK2HC")).to be_valid
    invalid = Supplier.new(code: "SUP-200", name: "不正", usdt_payment_address: "0x1234")
    expect(invalid).not_to be_valid
    expect(invalid.errors[:usdt_payment_address]).to be_present
  end

  it "Solana支払いアドレスは任意で、入れる場合はSolana形式のみ" do
    expect(Supplier.new(code: "SUP-200", name: "有り",
                        solana_payment_address: "FVen3X669xLzsi6N2V91DoiyzHzg1uAgqiT8jZ9nS96Z")).to be_valid
    invalid = Supplier.new(code: "SUP-200", name: "不正", solana_payment_address: "0x1234")
    expect(invalid).not_to be_valid
    expect(invalid.errors[:solana_payment_address]).to be_present
  end

  it "usdc_payment_testable? はアドレス登録済みのときだけ true" do
    expect(Supplier.new.usdc_payment_testable?).to be(false)
    supplier = Supplier.new(solana_payment_address: "FVen3X669xLzsi6N2V91DoiyzHzg1uAgqiT8jZ9nS96Z")
    expect(supplier.usdc_payment_testable?).to be(true)
  end

  it "payment_testable? はアドレス登録済みのときだけ true" do
    expect(Supplier.new.payment_testable?).to be(false)
    supplier = Supplier.new(usdt_payment_address: "TMVQGm1qAQYVdetCeGRRkTWYYrLXuHK2HC")
    expect(supplier.payment_testable?).to be(true)
  end

  it "Ethereum支払いアドレスは任意で、入れる場合はEthereum形式のみ" do
    expect(Supplier.new(code: "SUP-200", name: "有り",
                        ethereum_payment_address: "0x7E5F4552091A69125d5DfCb7b8C2659029395Bdf")).to be_valid
    invalid = Supplier.new(code: "SUP-200", name: "不正",
                           ethereum_payment_address: "TMVQGm1qAQYVdetCeGRRkTWYYrLXuHK2HC")
    expect(invalid).not_to be_valid
    expect(invalid.errors[:ethereum_payment_address]).to be_present
  end

  it "ethereum_payment_testable? はアドレス登録済みのときだけ true" do
    expect(Supplier.new.ethereum_payment_testable?).to be(false)
    supplier = Supplier.new(ethereum_payment_address: "0x7E5F4552091A69125d5DfCb7b8C2659029395Bdf")
    expect(supplier.ethereum_payment_testable?).to be(true)
  end

  it "can be destroyed when no inbound schedule references it" do
    supplier = Supplier.create!(code: "SUP-999", name: "未使用仕入先")
    expect { supplier.destroy }.to change { Supplier.count }.by(-1)
  end
end
