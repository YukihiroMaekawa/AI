# frozen_string_literal: true

require "rails_helper"

# ポイントロット操作（Customers::CustomerPoints::Lots）の前提担保。
# ロット操作は「顧客行ロック済み・トランザクション内」が前提のため、
# 生成時にその前提をクラス自身が守ることを固定する。
# 付与・消費・失効・残高整合の組み合わせ自体は
# customer_points_expiry_spec / customer_points_combinations_spec（C2）が担保する。
RSpec.describe Customers::CustomerPoints::Lots do
  def build_customer(balance: 0)
    Customer.create!(code: "CUS-LOT-#{SecureRandom.hex(2).upcase}",
                     name: "ロット顧客", point_balance: balance)
  end

  it "grants a lot expiring six months later and consumes it FEFO" do
    customer = build_customer
    lots = described_class.new(customer)
    older = lots.grant!(30, source_kind: "earned", granted_on: Date.new(2026, 1, 31))
    newer = lots.grant!(50, source_kind: "earned", granted_on: Date.new(2026, 6, 30))
    customer.update!(point_balance: 80)

    lots.consume!(40)

    expect(older.reload.remaining_points).to eq(0)
    expect(newer.reload.remaining_points).to eq(40)
    expect(older.expires_on).to eq(PointLot.expires_on_for(Date.new(2026, 1, 31)))
  end

  it "prepare_balance! reconciles a balance without lots into a migration lot" do
    customer = build_customer(balance: 25)

    described_class.new(customer).prepare_balance!

    expect(customer.point_lots.sum(:remaining_points)).to eq(25)
    expect(customer.point_lots.sole.source_kind).to eq("migration")
  end

  it "raises when consuming more than the lots hold" do
    customer = build_customer(balance: 10)
    lots = described_class.new(customer)
    lots.grant!(10, source_kind: "earned")

    expect { lots.consume!(11) }.to raise_error(/ポイントロットが不足/)
  end

  # テスト自体はトランザクションの中で走るため、接続の状態だけを
  # 「トランザクション外」に差し替えてガードを確認する
  it "refuses to be built outside a transaction because the row lock cannot be held" do
    customer = build_customer
    allow(Customer.connection).to receive(:transaction_open?).and_return(false)

    expect { described_class.new(customer) }
      .to raise_error(/トランザクションの中で/)
  end
end
