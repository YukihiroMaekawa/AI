# frozen_string_literal: true

require "rails_helper"

# 期限接近アラートの対象判定（Stock.expiry_alerts / #days_until_expiry）。
# 賞味期限7日前から期限切れ済みまでが対象で、残数0と期限なしは対象外。
RSpec.describe "Stock expiry alerts" do
  let(:today) { Date.new(2026, 12, 12) }

  # フィクスチャの在庫は期限なしのため、ここで作るロットだけが対象になる。
  # 同じ商品・棚・期限は一意なので、期限ごとに棚を分けて作る
  def create_lot(expiry_date:, quantity: 3, allocated_quantity: 0)
    shelf = Shelf.create!(location: locations(:a001), code: SecureRandom.hex(3).upcase, name: "期限テスト棚")
    Stock.create!(product_variant: product_variants(:one), shelf: shelf, quantity: quantity,
                  allocated_quantity: allocated_quantity, expiry_date: expiry_date)
  end

  it "includes lots expiring within 7 days and already expired, in expiry order" do
    expired = create_lot(expiry_date: today - 3)
    today_lot = create_lot(expiry_date: today)
    in_seven_days = create_lot(expiry_date: today + 7)

    alerts = Stock.expiry_alerts(today)

    expect(alerts.map(&:id)).to eq([ expired.id, today_lot.id, in_seven_days.id ])
  end

  it "excludes lots expiring in 8 days or later and lots without expiry" do
    create_lot(expiry_date: today + 8)
    create_lot(expiry_date: nil)

    expect(Stock.expiry_alerts(today)).to be_empty
  end

  it "excludes lots with no remaining quantity" do
    create_lot(expiry_date: today + 1, quantity: 0)
    create_lot(expiry_date: today - 1, quantity: 0)

    expect(Stock.expiry_alerts(today)).to be_empty
  end

  it "includes lots whose remaining quantity is fully allocated or expired" do
    allocated = create_lot(expiry_date: today + 2, quantity: 4, allocated_quantity: 4)
    expired = create_lot(expiry_date: today - 2, quantity: 5)

    alerts = Stock.expiry_alerts(today)

    # 引当済み・期限切れの内訳によらず、残数があれば対象になる
    expect(alerts.map(&:id)).to eq([ expired.id, allocated.id ])
    expect(expired.reload.expired_quantity).to eq(5)
  end

  it "orders lots with the same expiry date by lot number" do
    later = create_lot(expiry_date: today + 3)
    earlier = create_lot(expiry_date: today + 3)
    later.update_column(:lot_number, "LOT-20261212-000001")
    earlier.update_column(:lot_number, "LOT-20261212-000002")

    expect(Stock.expiry_alerts(today).map(&:id)).to eq([ later.id, earlier.id ])
  end

  it "days_until_expiry is positive before expiry, zero on the day, negative after" do
    expect(create_lot(expiry_date: today + 7).days_until_expiry(today)).to eq(7)
    expect(create_lot(expiry_date: today).days_until_expiry(today)).to eq(0)
    expect(create_lot(expiry_date: today - 3).days_until_expiry(today)).to eq(-3)
    expect(create_lot(expiry_date: nil).days_until_expiry(today)).to be_nil
  end
end
