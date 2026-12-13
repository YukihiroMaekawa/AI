# frozen_string_literal: true

require "rails_helper"

RSpec.describe Customer do
  it "is valid with code, name and contact fields" do
    customer = Customer.new(code: "CUS-100", name: "新規顧客", address: "東京都新宿区1-1",
                            phone: "090-0000-9999", email: "new@example.com")
    expect(customer).to be_valid
    expect(customer.point_balance).to eq(0)
  end

  it "requires a unique code and a name" do
    expect(Customer.new(code: customers(:cus_one).code, name: "重複")).not_to be_valid
    expect(Customer.new(code: "CUS-101")).not_to be_valid
    expect(Customer.new(name: "コードなし")).not_to be_valid
  end

  it "rejects a malformed email and a negative point balance" do
    expect(Customer.new(code: "CUS-102", name: "顧客", email: "not-an-email")).not_to be_valid
    expect(Customer.new(code: "CUS-103", name: "顧客", point_balance: -1)).not_to be_valid
  end

  it "label and label_with_points include code, name and balance" do
    expect(customers(:cus_one).label).to eq("CUS-001 顧客A")
    expect(customers(:cus_one).label_with_points).to eq("CUS-001 顧客A（ポイント残高 91pt）")
  end

  it "search filters by code and name" do
    expect(Customer.search(code: "002")).to eq([ customers(:cus_two) ])
    expect(Customer.search(name: "顧客A")).to eq([ customers(:cus_one) ])
    expect(Customer.search).to eq([ customers(:cus_one), customers(:cus_two) ])
  end

  it "cannot be destroyed while orders reference it" do
    customer = customers(:cus_one)
    expect(customer.destroy).to be_falsey
    expect(customer.errors[:base]).to include("注文が存在する顧客は削除できません")
  end

  it "cannot be destroyed while only point transactions remain" do
    customer = Customer.create!(code: "CUS-900", name: "履歴のみ顧客", point_balance: 10)
    PointTransaction.create!(customer: customer, order_number: "ORD-GONE-1",
                             kind: "earned", points: 10, balance_after: 10)
    expect(customer.destroy).to be_falsey
    expect(customer.errors[:base]).to include("ポイント履歴が存在する顧客は削除できません")
  end

  it "can be destroyed when unused" do
    customer = Customer.create!(code: "CUS-999", name: "未使用顧客")
    expect { customer.destroy }.to change { Customer.count }.by(-1)
  end

  it "recent_orders returns own orders newest first, capped at the limit" do
    customer = customers(:cus_one)
    orders(:ord_001).update_columns(created_at: 2.days.ago)
    orders(:ord_002).update_columns(created_at: 1.day.ago)
    expect(customer.recent_orders.map(&:order_number)).to eq(%w[ORD-2026-002 ORD-2026-001])

    21.times do |i|
      create_order_with_line(order_number: format("ORD-HIST-%02d", i),
                             product: products(:one), quantity: 1)
    end
    recent = customer.recent_orders
    expect(recent.size).to eq(Customer::RECENT_ORDERS_LIMIT)
    expect(recent.first.order_number).to eq("ORD-HIST-20")
  end

  it "recent_inquiries returns inquiries of own orders only, capped at the limit" do
    customer = customers(:cus_one)
    own = Inquiry.create!(subject: "自分の注文の問い合わせ", customer_name: "顧客A",
                          category: "delivery", order: orders(:ord_001))
    Inquiry.create!(subject: "他人の注文の問い合わせ", customer_name: "顧客B",
                    category: "delivery", order: orders(:ord_003))
    Inquiry.create!(subject: "注文に紐付かない問い合わせ", customer_name: "誰か",
                    category: "other")
    expect(customer.recent_inquiries).to eq([ own ])

    11.times do |i|
      Inquiry.create!(subject: "問い合わせ#{i}", customer_name: "顧客A",
                      category: "other", order: orders(:ord_001))
    end
    expect(customer.recent_inquiries.size).to eq(Customer::RECENT_INQUIRIES_LIMIT)
  end
end

RSpec.describe PointTransaction do
  it "validates kind, points and balance_after" do
    base = { customer: customers(:cus_one), order_number: "ORD-PT-1",
              kind: "earned", points: 5, balance_after: 96 }
    expect(PointTransaction.new(base)).to be_valid
    expect(PointTransaction.new(base.merge(kind: "bogus"))).not_to be_valid
    expect(PointTransaction.new(base.merge(points: 0))).not_to be_valid
    expect(PointTransaction.new(base.merge(points: -1))).not_to be_valid
    expect(PointTransaction.new(base.merge(balance_after: -1))).not_to be_valid
    expect(PointTransaction.new(base.merge(order_number: ""))).not_to be_valid
  end

  it "exposes Japanese kind labels" do
    expect(point_transactions(:ord_001_redeemed).kind_label).to eq("利用")
    expect(point_transactions(:ord_002_earned).kind_label).to eq("付与")
  end
end
