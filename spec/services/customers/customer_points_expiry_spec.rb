# frozen_string_literal: true

require "rails_helper"

# ポイント有効期限の複合条件（C2相当）: お金に準ずる残高のため、
# 期限境界（当日・前日・月末）× FEFO消費（単一・跨ぎ・全量・超過）×
# 失効（バッチ・遅延失効）× 返還・付与との組み合わせを固定する。
# 不変条件は「残高 = ロットの残り合計」。
RSpec.describe "Customers::CustomerPoints expiry" do
  around { |example| travel_to(Time.zone.local(2026, 12, 13, 12, 0, 0)) { example.run } }

  def build_customer(balance: 0)
    Customer.create!(code: "CUS-EXP-#{SecureRandom.hex(2).upcase}",
                     name: "期限顧客", point_balance: balance)
  end

  # 過去の付与を再現する: ロットを作り残高にも足す
  def grant(customer, points, expires_on:, source_kind: "earned")
    lot = customer.point_lots.create!(
      source_kind: source_kind, granted_points: points,
      remaining_points: points, expires_on: expires_on
    )
    customer.update!(point_balance: customer.point_balance + points)
    lot
  end

  def build_order(customer:, used_points: 0, quantity: 3, product: nil)
    # ポイント利用は金額確定注文のみのため、既定の商品には価格を付ける
    product ||= product_variants(:one).tap do |fixture_product|
      fixture_product.update!(price: 1000, tax_rate: 10) if fixture_product.price.nil?
    end
    order = Order.new(
      payment_method: "credit_card",
      customer: customer, used_points: used_points,
      order_number: "ORD-EXP-#{SecureRandom.hex(3).upcase}",
      recipient_name: "期限太郎", recipient_address: "東京都千代田区1-1-1",
      delivery_date: Date.new(2026, 12, 20)
    )
    order.order_lines.build(product_variant: product_variant_of(product), quantity: quantity)
    order
  end

  def expect_balance_matches_lots(customer)
    customer.reload
    expect(customer.point_lots.sum(:remaining_points)).to eq(customer.point_balance)
  end

  describe "expiry date calculation" do
    # [付与日, 有効期限日] 月末・うるう年の境界を含む
    [
      [ Date.new(2026, 1, 15), Date.new(2026, 7, 15) ],
      [ Date.new(2026, 8, 31), Date.new(2027, 2, 28) ],
      [ Date.new(2027, 8, 31), Date.new(2028, 2, 29) ],
      [ Date.new(2026, 12, 13), Date.new(2027, 6, 13) ]
    ].each do |granted_on, expires_on|
      it "granted #{granted_on} expires on #{expires_on}" do
        expect(PointLot.expires_on_for(granted_on)).to eq(expires_on)
      end
    end
  end

  describe "FEFO consumption on redeem" do
    # ロット構成: 期限+10日 30pt / 期限+100日 50pt（残高80pt）
    # [使用, 登録可否, 登録後残高, ロット残り（早い順）]
    [
      [ 1, true, 79, [ 29, 50 ] ],
      [ 30, true, 50, [ 0, 50 ] ],
      [ 31, true, 49, [ 0, 49 ] ],
      [ 80, true, 0, [ 0, 0 ] ],
      [ 81, false, 80, [ 30, 50 ] ]
    ].each do |used, ok, balance, remaining|
      it "used=#{used} -> #{ok ? 'redeems' : 'rejects'}, lots #{remaining}" do
        customer = build_customer
        grant(customer, 30, expires_on: Date.current + 10)
        grant(customer, 50, expires_on: Date.current + 100)

        order = build_order(customer: customer, used_points: used)
        expect(order.save).to eq(ok)
        expect(customer.reload.point_balance).to eq(balance)
        expect(customer.point_lots.fefo.pluck(:remaining_points)).to eq(remaining)
        expect_balance_matches_lots(customer)
      end
    end

    it "consumes lots with the same expiry in grant order" do
      customer = build_customer
      first = grant(customer, 10, expires_on: Date.current + 10)
      second = grant(customer, 10, expires_on: Date.current + 10)

      expect(build_order(customer: customer, used_points: 15).save).to be_truthy

      expect(first.reload.remaining_points).to eq(0)
      expect(second.reload.remaining_points).to eq(5)
      expect_balance_matches_lots(customer)
    end

    it "does not touch lots when no points are used" do
      customer = build_customer
      lot = grant(customer, 10, expires_on: Date.current + 10)

      expect(build_order(customer: customer, used_points: 0).save).to be_truthy

      expect(lot.reload.remaining_points).to eq(10)
      expect(customer.reload.point_balance).to eq(10)
    end
  end

  describe "expiry boundary on redeem" do
    it "allows using points on the expiry date itself" do
      customer = build_customer
      grant(customer, 10, expires_on: Date.current)

      expect(build_order(customer: customer, used_points: 10).save).to be_truthy
      expect(customer.reload.point_balance).to eq(0)
      expect_balance_matches_lots(customer)
    end

    it "rejects using points the day after expiry, then the batch expires them" do
      customer = build_customer
      grant(customer, 10, expires_on: Date.current - 1)
      grant(customer, 5, expires_on: Date.current + 30)

      # 期限切れ分は使えない（残高表示は15ptでも利用可能は5pt）
      order = build_order(customer: customer, used_points: 6)
      expect(order.save).to be_falsey
      expect(order.errors[:used_points]).to be_present
      # 利用失敗時は遅延失効も巻き戻る（失効はバッチが正）
      expect(customer.reload.point_balance).to eq(15)

      result = Customers::PointExpirer.call
      expect(result).to eq(customers: 1, points: 10)
      expect(customer.reload.point_balance).to eq(5)
      expired_tx = customer.point_transactions.find_by(kind: "expired")
      expect(expired_tx.points).to eq(10)
      expect(expired_tx.balance_after).to eq(5)
      expect(expired_tx.order_number).to be_nil
      expect_balance_matches_lots(customer)
    end

    it "lazily expires overdue lots when a redeem succeeds within the usable balance" do
      customer = build_customer
      grant(customer, 10, expires_on: Date.current - 1)
      grant(customer, 5, expires_on: Date.current + 30)

      expect(build_order(customer: customer, used_points: 5).save).to be_truthy

      expect(customer.reload.point_balance).to eq(0)
      expect(customer.point_transactions.reorder(:id).pluck(:kind))
        .to eq(%w[expired redeemed])
      expect(customer.point_transactions.reorder(:id).pluck(:balance_after)).to eq([ 5, 0 ])
      expect_balance_matches_lots(customer)
    end
  end

  describe "expiry batch" do
    it "expires only overdue lots, per customer, and is idempotent" do
      customer_a = build_customer
      grant(customer_a, 10, expires_on: Date.current - 5)
      grant(customer_a, 7, expires_on: Date.current - 1)
      grant(customer_a, 3, expires_on: Date.current)
      customer_b = build_customer
      grant(customer_b, 20, expires_on: Date.current + 1)
      customer_c = build_customer
      grant(customer_c, 4, expires_on: Date.current - 1)

      result = Customers::PointExpirer.call

      expect(result).to eq(customers: 2, points: 21)
      expect(customer_a.reload.point_balance).to eq(3)
      expect(customer_b.reload.point_balance).to eq(20)
      expect(customer_c.reload.point_balance).to eq(0)
      # 顧客ごとに失効台帳は1行（複数ロット分をまとめる）
      expect(customer_a.point_transactions.where(kind: "expired").sole.points).to eq(17)
      expect(customer_b.point_transactions.where(kind: "expired")).to be_empty
      [ customer_a, customer_b, customer_c ].each { |c| expect_balance_matches_lots(c) }

      # 再実行しても二重失効しない
      expect(Customers::PointExpirer.call).to eq(customers: 0, points: 0)
      expect(customer_a.reload.point_balance).to eq(3)
      expect(customer_a.point_transactions.where(kind: "expired").count).to eq(1)
    end

    it "expires only the remaining points of a partially consumed lot" do
      customer = build_customer
      grant(customer, 30, expires_on: Date.current + 10)
      grant(customer, 50, expires_on: Date.current + 100)
      expect(build_order(customer: customer, used_points: 10).save).to be_truthy

      # 期限の早いロットの期限が過ぎた状態にする
      customer.point_lots.fefo.first.update!(expires_on: Date.current - 1)
      expect(Customers::PointExpirer.call).to eq(customers: 1, points: 20)

      expect(customer.reload.point_balance).to eq(50)
      expect_balance_matches_lots(customer)
    end

    it "does nothing when no lots are overdue" do
      customer = build_customer
      grant(customer, 10, expires_on: Date.current)

      expect(Customers::PointExpirer.call).to eq(customers: 0, points: 0)
      expect(customer.reload.point_balance).to eq(10)
      expect(customer.point_transactions).to be_empty
    end
  end

  describe "earn creates a lot" do
    def stocked_product(code:)
      create_stocked_product(code: code, quantity: 100, price: 91, tax_rate: 10,
                             shelf: shelves(:a001_001))[:product]
    end

    it "grants a lot expiring six months after shipment completion" do
      customer = build_customer
      grant(customer, 10, expires_on: Date.current - 1)
      product = stocked_product(code: "PT-EXP-EARN")
      order = build_order(customer: customer, quantity: 4, product: product)
      order.save!
      Orders::OrderAllocator::Allocate.new(order, warehouse: warehouses(:main)).call
      Shipping::BoxPacker.new(order.reload).call
      order.allocations.update_all(inspected_at: Time.current)

      Shipping::BoxShipper.new(order.reload.shipment_boxes.sole).call

      # 付与前に期限切れ分が遅延失効し、付与分は新規ロットになる
      expect(customer.reload.point_balance).to eq(4)
      lot = customer.point_lots.available.sole
      expect(lot.source_kind).to eq("earned")
      expect(lot.granted_points).to eq(4)
      expect(lot.remaining_points).to eq(4)
      expect(lot.expires_on).to eq(Date.new(2027, 6, 13))
      expect(lot.point_transaction.kind).to eq("earned")
      expect(customer.point_transactions.reorder(:id).pluck(:kind)).to eq(%w[expired earned])
      expect_balance_matches_lots(customer)
    end
  end

  describe "refund restores the original lot" do
    it "returns points to the original lot without extending its expiry" do
      customer = build_customer
      lot = grant(customer, 30, expires_on: Date.current + 5)
      order = build_order(customer: customer, used_points: 12)
      order.save!
      expect(customer.reload.point_balance).to eq(18)

      order.cancel!

      expect(customer.reload.point_balance).to eq(30)
      # 新規ロットは作られず、元のロットの残りと期限がそのまま戻る
      expect(customer.point_lots.count).to eq(1)
      expect(lot.reload.remaining_points).to eq(30)
      expect(lot.expires_on).to eq(Date.current + 5)
      expect(customer.point_transactions.find_by(kind: "refunded").points).to eq(12)
      expect_balance_matches_lots(customer)
    end

    it "returns points as a grace lot when the original lot already expired" do
      customer = build_customer
      grant(customer, 10, expires_on: Date.current + 5)
      order = build_order(customer: customer, used_points: 10)
      order.save!

      # 返還時点で元のロットの期限を過ぎていた分は、返還日から
      # REFUND_GRACE_DAYS 日だけ有効な猶予ロットとして戻り、使える
      customer.point_lots.update_all(expires_on: Date.current - 1)
      order.cancel!
      expect(customer.reload.point_balance).to eq(10)
      grace_lot = customer.point_lots.available.sole
      expect(grace_lot.source_kind).to eq("refunded")
      expect(grace_lot.expires_on).to eq(Date.current + PointLot::REFUND_GRACE_DAYS)
      expect(build_order(customer: customer, used_points: 10).save).to be_truthy
      expect(customer.reload.point_balance).to eq(0)
      expect_balance_matches_lots(customer)
    end
  end

  describe "manual adjustment lots" do
    it "creates a lot expiring six months after a manual increase" do
      customer = build_customer

      transaction = Customers::CustomerPoints::Adjust.call(customer, direction: "increase",
                                           points: 50, reason: "キャンペーン")

      lot = customer.point_lots.sole
      expect(lot.source_kind).to eq("manual_increase")
      expect(lot.remaining_points).to eq(50)
      expect(lot.expires_on).to eq(Date.new(2027, 6, 13))
      expect(lot.point_transaction).to eq(transaction)
      expect(customer.reload.point_balance).to eq(50)
      expect_balance_matches_lots(customer)
    end

    it "consumes lots FEFO on a manual decrease" do
      customer = build_customer
      grant(customer, 30, expires_on: Date.current + 10)
      grant(customer, 50, expires_on: Date.current + 100)

      Customers::CustomerPoints::Adjust.call(customer, direction: "decrease", points: 40)

      expect(customer.point_lots.fefo.pluck(:remaining_points)).to eq([ 0, 40 ])
      expect(customer.reload.point_balance).to eq(40)
      expect_balance_matches_lots(customer)
    end

    it "cannot decrease beyond the unexpired balance" do
      customer = build_customer
      grant(customer, 10, expires_on: Date.current - 1)
      grant(customer, 5, expires_on: Date.current + 30)

      expect {
        Customers::CustomerPoints::Adjust.call(customer, direction: "decrease", points: 6)
      }.to raise_error(Customers::CustomerPoints::ExceedsBalance)
      # 失敗時は遅延失効も巻き戻る
      expect(customer.reload.point_balance).to eq(15)
      expect(customer.point_transactions.where(kind: "expired")).to be_empty

      Customers::CustomerPoints::Adjust.call(customer, direction: "decrease", points: 5)
      expect(customer.reload.point_balance).to eq(0)
      expect(customer.point_transactions.reorder(:id).pluck(:kind))
        .to eq(%w[expired manual_decrease])
      expect_balance_matches_lots(customer)
    end
  end

  describe "reconciliation with lot-less balance" do
    it "treats a balance without lots as a migration lot on first use" do
      customer = build_customer(balance: 100)

      expect(build_order(customer: customer, used_points: 30).save).to be_truthy

      lot = customer.point_lots.sole
      expect(lot.source_kind).to eq("migration")
      expect(lot.granted_points).to eq(100)
      expect(lot.remaining_points).to eq(70)
      expect(lot.expires_on).to eq(Date.new(2027, 6, 13))
      expect(customer.reload.point_balance).to eq(70)
      expect_balance_matches_lots(customer)
    end

    it "trims excess lots from the latest expiry when balance was lowered directly" do
      customer = build_customer
      grant(customer, 30, expires_on: Date.current + 10)
      grant(customer, 50, expires_on: Date.current + 100)
      customer.update!(point_balance: 60)

      expect(build_order(customer: customer, used_points: 60).save).to be_truthy

      expect(customer.point_lots.fefo.pluck(:remaining_points)).to eq([ 0, 0 ])
      expect(customer.reload.point_balance).to eq(0)
      expect_balance_matches_lots(customer)
    end
  end

  describe "expiring soon display values" do
    it "counts lots expiring within 30 days including today, excluding overdue and empty" do
      customer = build_customer
      grant(customer, 10, expires_on: Date.current)
      grant(customer, 20, expires_on: Date.current + 30)
      grant(customer, 40, expires_on: Date.current + 31)
      grant(customer, 80, expires_on: Date.current - 1)
      empty = grant(customer, 5, expires_on: Date.current + 1)
      empty.update!(remaining_points: 0)
      customer.update!(point_balance: customer.point_balance - 5)

      expect(customer.expiring_soon_points).to eq(30)
      expect(customer.nearest_point_expires_on).to eq(Date.current - 1)
    end
  end

  describe "guards" do
    it "blocks deleting a customer that has point lots" do
      customer = build_customer
      grant(customer, 10, expires_on: Date.current + 10)

      expect(customer.destroy).to be_falsey
      expect(customer.errors[:base]).to be_present
    end

    it "requires an order number for order-linked transactions but not for expiry" do
      customer = build_customer
      expired = PointTransaction.new(customer: customer, kind: "expired",
                                     points: 1, balance_after: 0)
      expect(expired).to be_valid

      earned = PointTransaction.new(customer: customer, kind: "earned",
                                    points: 1, balance_after: 1)
      expect(earned).not_to be_valid
      expect(earned.errors[:order_number]).to be_present
    end

    it "rejects a lot whose remaining points exceed the granted points" do
      customer = build_customer
      lot = customer.point_lots.new(source_kind: "earned", granted_points: 10,
                                    remaining_points: 11,
                                    expires_on: Date.current + 10)
      expect(lot).not_to be_valid
    end
  end
end
