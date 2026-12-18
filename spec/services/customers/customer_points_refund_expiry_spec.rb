# frozen_string_literal: true

require "rails_helper"

# ポイント返還と有効期限の複合条件（C2相当）: お金に準ずる残高のため、
# ロット構成（単一・跨ぎ・期限切れ混在）× 返還タイミング（期限内・
# 期限当日・期限後）× 繰り返し（登録→キャンセル）× 内訳なし注文の
# 組み合わせを固定する。不変条件は「残高 = ロットの残り合計」と
# 「返還で有効期限が延びないこと」。
RSpec.describe "Customers::CustomerPoints refund expiry" do
  around { |example| travel_to(Time.zone.local(2026, 12, 13, 12, 0, 0)) { example.run } }

  def build_customer(balance: 0)
    Customer.create!(code: "CUS-RFD-#{SecureRandom.hex(2).upcase}",
                     name: "返還顧客", point_balance: balance)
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

  def build_order(customer:, used_points: 0)
    product = product_variants(:one).tap do |fixture_product|
      fixture_product.update!(price: 1000, tax_rate: 10) if fixture_product.price.nil?
    end
    order = Order.new(
      payment_method: "credit_card",
      customer: customer, used_points: used_points,
      order_number: "ORD-RFD-#{SecureRandom.hex(3).upcase}",
      recipient_name: "返還太郎", recipient_address: "東京都千代田区1-1-1",
      delivery_date: Date.new(2026, 12, 20)
    )
    order.order_lines.build(product_variant: product_variant_of(product), quantity: 3)
    order
  end

  def expect_balance_matches_lots(customer)
    customer.reload
    expect(customer.point_lots.sum(:remaining_points)).to eq(customer.point_balance)
  end

  describe "consumption breakdown recording" do
    it "records which lots were consumed, per lot" do
      customer = build_customer
      early = grant(customer, 30, expires_on: Date.current + 10)
      late = grant(customer, 50, expires_on: Date.current + 100)

      order = build_order(customer: customer, used_points: 40)
      order.save!

      redeemed = customer.point_transactions.find_by(kind: "redeemed")
      consumptions = redeemed.point_lot_consumptions.order(:id)
      expect(consumptions.map { |c| [ c.point_lot_id, c.points ] })
        .to eq([ [ early.id, 30 ], [ late.id, 10 ] ])
      expect_balance_matches_lots(customer)
    end

    it "records nothing when no points are used" do
      customer = build_customer
      grant(customer, 10, expires_on: Date.current + 10)

      build_order(customer: customer, used_points: 0).save!

      expect(PointLotConsumption.count).to eq(0)
    end
  end

  describe "refund across multiple lots" do
    it "restores each lot to its pre-redeem remaining and expiry" do
      customer = build_customer
      early = grant(customer, 30, expires_on: Date.current + 10)
      late = grant(customer, 50, expires_on: Date.current + 100)
      order = build_order(customer: customer, used_points: 40)
      order.save!
      expect([ early.reload.remaining_points, late.reload.remaining_points ]).to eq([ 0, 40 ])

      order.cancel!

      expect(customer.reload.point_balance).to eq(80)
      expect([ early.reload.remaining_points, late.reload.remaining_points ]).to eq([ 30, 50 ])
      expect(early.expires_on).to eq(Date.current + 10)
      expect(late.expires_on).to eq(Date.current + 100)
      expect(customer.point_lots.where(source_kind: "refunded")).to be_empty
      expect_balance_matches_lots(customer)
    end

    it "restores a full-balance redeem exactly" do
      customer = build_customer
      lot = grant(customer, 25, expires_on: Date.current + 3)
      order = build_order(customer: customer, used_points: 25)
      order.save!
      expect(customer.reload.point_balance).to eq(0)

      order.cancel!

      expect(customer.reload.point_balance).to eq(25)
      expect(lot.reload.remaining_points).to eq(25)
      expect_balance_matches_lots(customer)
    end
  end

  describe "repeated order and cancel" do
    it "never extends the expiry no matter how often it repeats" do
      customer = build_customer
      lot = grant(customer, 30, expires_on: Date.current + 5)

      3.times do
        order = build_order(customer: customer, used_points: 30)
        order.save!
        order.cancel!
        expect(customer.reload.point_balance).to eq(30)
        expect(lot.reload.remaining_points).to eq(30)
        expect(lot.expires_on).to eq(Date.current + 5)
        expect(customer.point_lots.count).to eq(1)
        expect_balance_matches_lots(customer)
      end
    end

    it "expires the restored points on the original date" do
      customer = build_customer
      grant(customer, 30, expires_on: Date.current + 5)
      order = build_order(customer: customer, used_points: 30)
      order.save!
      order.cancel!

      # 元の期限日を過ぎれば、返還済み分もそのまま失効する
      customer.point_lots.update_all(expires_on: Date.current - 1)
      expect(Customers::PointExpirer.call).to eq(customers: 1, points: 30)
      expect(customer.reload.point_balance).to eq(0)
      expect_balance_matches_lots(customer)
    end
  end

  describe "refund timing boundaries" do
    it "restores to the original lot when refunded on the expiry date" do
      customer = build_customer
      lot = grant(customer, 10, expires_on: Date.current + 5)
      order = build_order(customer: customer, used_points: 10)
      order.save!

      # 期限日当日（まだ使える日）に返還した状態にする
      lot.update!(expires_on: Date.current)
      order.cancel!
      expect(customer.reload.point_balance).to eq(10)
      expect(lot.reload.remaining_points).to eq(10)
      expect(lot.expires_on).to eq(Date.current)
      expect(customer.point_lots.count).to eq(1)
      expect_balance_matches_lots(customer)
    end

    it "gives a grace lot expiring REFUND_GRACE_DAYS after a late refund" do
      customer = build_customer
      grant(customer, 10, expires_on: Date.current + 5)
      order = build_order(customer: customer, used_points: 10)
      order.save!

      # 元の期限を過ぎてから返還した状態にする
      customer.point_lots.update_all(expires_on: Date.current - 2)
      order.cancel!
      expect(customer.reload.point_balance).to eq(10)
      grace_lot = customer.point_lots.available.sole
      expect(grace_lot.source_kind).to eq("refunded")
      expect(grace_lot.remaining_points).to eq(10)
      expect(grace_lot.expires_on).to eq(Date.current + PointLot::REFUND_GRACE_DAYS)
      expect_balance_matches_lots(customer)
    end

    it "restores unexpired lots and graces only the expired portion" do
      customer = build_customer
      early = grant(customer, 30, expires_on: Date.current + 5)
      late = grant(customer, 50, expires_on: Date.current + 100)
      order = build_order(customer: customer, used_points: 40)
      order.save!

      # 早いロットだけ期限を過ぎた状態で返還する
      early.update!(expires_on: Date.current - 2)
      order.cancel!
      expect(customer.reload.point_balance).to eq(80)
      # 期限内のロットは元の残りへ戻り、期限切れ分30ptだけ猶予ロットになる
      expect(late.reload.remaining_points).to eq(50)
      expect(early.reload.remaining_points).to eq(0)
      grace_lot = customer.point_lots.find_by(source_kind: "refunded")
      expect(grace_lot.remaining_points).to eq(30)
      expect(grace_lot.expires_on).to eq(Date.current + PointLot::REFUND_GRACE_DAYS)
      expect_balance_matches_lots(customer)
    end

    it "does not extend a grace lot when it is redeemed and refunded again in time" do
      customer = build_customer
      grant(customer, 10, expires_on: Date.current + 5)
      order = build_order(customer: customer, used_points: 10)
      order.save!
      customer.point_lots.update_all(expires_on: Date.current - 1)
      order.cancel!
      grace_lot = customer.point_lots.available.sole
      grace_expires_on = grace_lot.expires_on

      customer.reload
      second = build_order(customer: customer, used_points: 10)
      second.save!
      second.cancel!

      expect(customer.reload.point_balance).to eq(10)
      expect(grace_lot.reload.remaining_points).to eq(10)
      expect(grace_lot.expires_on).to eq(grace_expires_on)
      expect(customer.point_lots.where(source_kind: "refunded").count).to eq(1)
      expect_balance_matches_lots(customer)
    end
  end

  describe "orders without a consumption breakdown" do
    it "falls back to a fresh six-month lot for pre-existing redemptions" do
      customer = build_customer
      grant(customer, 30, expires_on: Date.current + 5)
      order = build_order(customer: customer, used_points: 12)
      order.save!
      # 内訳記録の導入前に利用した注文を再現する
      PointLotConsumption.delete_all

      order.cancel!

      expect(customer.reload.point_balance).to eq(30)
      refund_lot = customer.point_lots.find_by(source_kind: "refunded")
      expect(refund_lot.remaining_points).to eq(12)
      expect(refund_lot.expires_on).to eq(Date.new(2027, 6, 13))
      expect_balance_matches_lots(customer)
    end
  end

  describe "refund with revocation debt offset" do
    it "offsets the debt from the later-expiring portion and restores only the credited part" do
      customer = build_customer
      early = grant(customer, 30, expires_on: Date.current + 10)
      late = grant(customer, 50, expires_on: Date.current + 100)
      order = build_order(customer: customer, used_points: 40)
      order.save!
      customer.update!(point_revocation_debt: 15)

      order.cancel!

      # 返還40ptのうち15ptは未回収分と相殺され、残り25ptだけ戻る。
      # 相殺分は期限の遅い消費分から充てるため、期限の近いロットへ25pt戻る
      expect(customer.reload.point_balance).to eq(65)
      expect(customer.point_revocation_debt).to eq(0)
      expect([ early.reload.remaining_points, late.reload.remaining_points ]).to eq([ 25, 40 ])
      expect(customer.point_lots.where(source_kind: "refunded")).to be_empty
      expect_balance_matches_lots(customer)
    end

    it "restores nothing when the debt covers the whole refund" do
      customer = build_customer
      lot = grant(customer, 30, expires_on: Date.current + 10)
      order = build_order(customer: customer, used_points: 30)
      order.save!
      customer.update!(point_revocation_debt: 30)

      order.cancel!

      expect(customer.reload.point_balance).to eq(0)
      expect(customer.point_revocation_debt).to eq(0)
      expect(lot.reload.remaining_points).to eq(0)
      expect_balance_matches_lots(customer)
    end
  end

  describe "guards" do
    it "rejects a consumption with non-positive points" do
      customer = build_customer
      lot = grant(customer, 10, expires_on: Date.current + 10)
      transaction = customer.point_transactions.create!(
        kind: "redeemed", points: 1, balance_after: 9, order_number: "ORD-RFD-X"
      )
      consumption = transaction.point_lot_consumptions.new(point_lot: lot, points: 0)
      expect(consumption).not_to be_valid
    end

    it "rejects duplicate consumptions for the same transaction and lot" do
      customer = build_customer
      lot = grant(customer, 10, expires_on: Date.current + 10)
      transaction = customer.point_transactions.create!(
        kind: "redeemed", points: 1, balance_after: 9, order_number: "ORD-RFD-Y"
      )
      transaction.point_lot_consumptions.create!(point_lot: lot, points: 1)
      duplicate = transaction.point_lot_consumptions.new(point_lot: lot, points: 1)
      expect(duplicate).not_to be_valid
    end
  end
end
