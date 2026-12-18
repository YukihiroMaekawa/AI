# frozen_string_literal: true

require "rails_helper"

# ポイント改善4（未出荷中の使用ポイント変更）の複合条件（C2相当）:
# お金に準ずるため、増減方向 × 残高上限（現在の使用分を含む）×
# 注文金額上限 × 明細差し替え × キャンセル・削除の返還との
# 組み合わせを実DBで固定する。差分だけが台帳「利用／返還」に残り、
# 不変条件は「残高 = ロットの残り合計」。
RSpec.describe "Customers::CustomerPoints redemption change" do
  # 税抜1,000円・税率10%で1個税込1,100円の商品
  let(:item) do
    create_product(code: "PT-CHG-ITEM", name: "変更商品", category: "食品",
                    weight_grams: 100, packing_type: "small", price: 1000, tax_rate: 10)
  end
  let(:unpriced) do
    create_product(code: "PT-CHG-UNPRICED", name: "価格未設定商品", category: "食品",
                    weight_grams: 100, packing_type: "small")
  end

  def build_customer(balance:)
    Customer.create!(code: "CUS-CHG-#{SecureRandom.hex(2).upcase}",
                     name: "変更顧客", point_balance: balance)
  end

  def create_order(customer:, used_points: 0, quantity: 1, product: item)
    order = Order.new(
      payment_method: "credit_card",
      customer: customer, used_points: used_points,
      order_number: "ORD-CHG-#{SecureRandom.hex(3).upcase}",
      recipient_name: "変更太郎", recipient_address: "東京都千代田区1-1-1",
      delivery_date: Date.current + 7, status: "pending"
    )
    order.build_lines([ { product_variant_id: product.id, quantity: quantity } ])
    order.save!
    order
  end

  def ledger(order)
    PointTransaction.where(order_id: order.id).order(:id).pluck(:kind, :points, :balance_after)
  end

  def expect_balance_matches_lots(customer)
    customer.reload
    expect(customer.point_lots.sum(:remaining_points)).to eq(customer.point_balance)
  end

  describe "差分精算（増やす・減らす・変えない）" do
    # 残高500pt・注文金額1,100円
    # [登録時の使用, 変更後, 変更可否, 変更後残高, 台帳（種別・ポイント）]
    [
      [ 100, 100, true, 400, [ [ "redeemed", 100 ] ] ],
      [ 100, 300, true, 200, [ [ "redeemed", 100 ], [ "redeemed", 200 ] ] ],
      [ 100, 0, true, 500, [ [ "redeemed", 100 ], [ "refunded", 100 ] ] ],
      [ 0, 500, true, 0, [ [ "redeemed", 500 ] ] ],
      [ 500, 0, true, 500, [ [ "redeemed", 500 ], [ "refunded", 500 ] ] ],
      [ 100, 501, false, 400, [ [ "redeemed", 100 ] ] ],
      [ 0, 501, false, 500, [] ]
    ].each do |initial, changed, ok, balance, expected_ledger|
      it "used #{initial} -> #{changed} (ok=#{ok})" do
        customer = build_customer(balance: 500)
        order = create_order(customer: customer, used_points: initial)

        expect(order.update(used_points: changed)).to eq(ok)
        expect(order.reload.used_points).to eq(ok ? changed : initial)
        expect(customer.reload.point_balance).to eq(balance)
        expect(ledger(order).map { |kind, points, _| [ kind, points ] }).to eq(expected_ledger)
        # ロットを持たない残高は最初のポイント操作で整合するため、
        # 操作が起きなかったケースではロット合計との一致を求めない
        expect_balance_matches_lots(customer) if ok
      end
    end

    it "注文金額（クーポン割引後）を超える変更は弾く" do
      customer = build_customer(balance: 2000)
      order = create_order(customer: customer, used_points: 100)

      expect(order.update(used_points: 1100)).to be(true)
      expect(customer.reload.point_balance).to eq(900)
      expect(order.reload.total_amount).to eq(0)

      expect(order.update(used_points: 1101)).to be(false)
      expect(order.errors[:used_points].join).to include("1100円")
      expect(customer.reload.point_balance).to eq(900)
      expect(order.reload.used_points).to eq(1100)
    end

    it "差分ゼロの精算は何もしない" do
      customer = build_customer(balance: 500)
      order = create_order(customer: customer, used_points: 100)

      expect(Customers::CustomerPoints::AdjustRedemption.call(order, from: 100, to: 100))
        .to be(true)
      expect(customer.reload.point_balance).to eq(400)
      expect(ledger(order).size).to eq(1)
    end

    it "減らした分は付与取消の未回収分と先に相殺される" do
      customer = build_customer(balance: 500)
      order = create_order(customer: customer, used_points: 300)
      customer.update!(point_revocation_debt: 150)

      order.update!(used_points: 100)

      # 差分200ptのうち150ptは未回収分と相殺され、残り50ptだけ戻る
      expect(customer.reload.point_balance).to eq(250)
      expect(customer.point_revocation_debt).to eq(0)
      refunded = PointTransaction.where(order_id: order.id, kind: "refunded").sole
      expect(refunded.reason).to include("未回収分150ptと相殺")
      expect(customer.point_lots.where(source_kind: "refunded")).to be_empty
      expect_balance_matches_lots(customer)
    end

    it "複数回変更しても差分だけが台帳に残る" do
      customer = build_customer(balance: 500)
      order = create_order(customer: customer, used_points: 100)

      order.update!(used_points: 300)
      order.update!(used_points: 50)
      order.update!(used_points: 200)

      expect(customer.reload.point_balance).to eq(300)
      expect(ledger(order)).to eq(
        [ [ "redeemed", 100, 400 ], [ "redeemed", 200, 200 ],
          [ "refunded", 250, 450 ], [ "redeemed", 150, 300 ] ]
      )
      expect_balance_matches_lots(customer)
    end
  end

  describe "キャンセル・削除の返還との組み合わせ" do
    it "一部返還済みでもキャンセルで現在の使用分が返る" do
      customer = build_customer(balance: 500)
      order = create_order(customer: customer, used_points: 300)
      order.update!(used_points: 100)

      expect(order.cancel!).to be(true)
      expect(customer.reload.point_balance).to eq(500)
      expect(ledger(order).map { |kind, points, _| [ kind, points ] }).to eq(
        [ [ "redeemed", 300 ], [ "refunded", 200 ], [ "refunded", 100 ] ]
      )
      expect(order.reload.points_refunded_at).to be_present

      # 二重キャンセル・削除でも返還は増えない
      expect(order.cancel!).to be(false)
      order.destroy!
      expect(customer.reload.point_balance).to eq(500)
    end

    it "変更後に未出荷注文を削除すると現在の使用分が返る" do
      customer = build_customer(balance: 500)
      order = create_order(customer: customer, used_points: 100)
      order.update!(used_points: 250)

      order.destroy!
      expect(customer.reload.point_balance).to eq(500)
    end

    it "0まで減らした注文をキャンセルしても返還は起きない" do
      customer = build_customer(balance: 500)
      order = create_order(customer: customer, used_points: 100)
      order.update!(used_points: 0)

      expect(order.cancel!).to be(true)
      expect(customer.reload.point_balance).to eq(500)
      expect(ledger(order).map { |kind, points, _| [ kind, points ] }).to eq(
        [ [ "redeemed", 100 ], [ "refunded", 100 ] ]
      )
    end
  end

  describe "変更できない状態・項目" do
    %w[allocated packed partially_shipped shipped partially_returned fully_returned cancelled]
      .each do |status|
      it "#{status} では使用ポイントを変更できない" do
        customer = build_customer(balance: 500)
        order = create_order(customer: customer, used_points: 100)
        order.update_columns(status: status)

        expect(order.update(used_points: 200)).to be(false)
        expect(customer.reload.point_balance).to eq(400)
        expect(order.reload.used_points).to eq(100)
      end
    end

    it "顧客は使用ポイントと同時でも変更できない" do
      customer = build_customer(balance: 500)
      other = build_customer(balance: 500)
      order = create_order(customer: customer, used_points: 100)

      expect(order.update(customer: other, used_points: 200)).to be(false)
      expect(order.errors[:customer_id]).to be_present
      expect(customer.reload.point_balance).to eq(400)
      expect(other.reload.point_balance).to eq(500)
    end

    it "付与済みの注文では変更できない" do
      customer = build_customer(balance: 500)
      order = create_order(customer: customer, used_points: 100)
      order.update_columns(points_earned_at: Time.current, earned_points: 10)

      expect(order.update(used_points: 200)).to be(false)
      expect(customer.reload.point_balance).to eq(400)
    end
  end

  describe "明細差し替えとの組み合わせ" do
    it "明細を増やして使用ポイントも増やせる" do
      customer = build_customer(balance: 2000)
      order = create_order(customer: customer, used_points: 100)

      order.update_with_lines({ used_points: 2000 },
                              [ { product_variant_id: item.id, quantity: 2 } ])
      expect(order.reload.used_points).to eq(2000)
      expect(order.total_amount).to eq(200)
      expect(customer.reload.point_balance).to eq(0)
    end

    it "明細を減らすときは使用ポイントを同時に下げれば通る" do
      customer = build_customer(balance: 2000)
      order = create_order(customer: customer, used_points: 1500, quantity: 2)

      expect do
        order.update_with_lines({ used_points: 1500 },
                                [ { product_variant_id: item.id, quantity: 1 } ])
      end.to raise_error(ActiveRecord::RecordInvalid)
      expect(customer.reload.point_balance).to eq(500)
      expect(order.reload.used_points).to eq(1500)

      order.update_with_lines({ used_points: 1100 },
                              [ { product_variant_id: item.id, quantity: 1 } ])
      expect(order.reload.total_amount).to eq(0)
      expect(customer.reload.point_balance).to eq(900)
      expect_balance_matches_lots(customer)
    end

    it "価格未設定の明細では増やせず、0へ下げれば差し替えできる" do
      customer = build_customer(balance: 500)
      unpriced_order = create_order(customer: customer, used_points: 0, product: unpriced)
      expect(unpriced_order.update(used_points: 1)).to be(false)
      expect(unpriced_order.errors[:used_points].join).to include("価格が未設定")
      expect(customer.reload.point_balance).to eq(500)

      order = create_order(customer: customer, used_points: 100)
      order.update_with_lines({ used_points: 0 },
                              [ { product_variant_id: unpriced.id, quantity: 1 } ])
      expect(order.reload.used_points).to eq(0)
      expect(customer.reload.point_balance).to eq(500)
    end
  end

  describe "ロット（FEFO・返還ロット・遅延失効）" do
    def grant(customer, points, expires_on:)
      lot = customer.point_lots.create!(
        source_kind: "earned", granted_points: points,
        remaining_points: points, expires_on: expires_on
      )
      customer.update!(point_balance: customer.point_balance + points)
      lot
    end

    it "追加利用は期限の早いロットから消費する" do
      customer = build_customer(balance: 0)
      grant(customer, 30, expires_on: Date.current + 10)
      grant(customer, 50, expires_on: Date.current + 100)
      order = create_order(customer: customer, used_points: 10)

      order.update!(used_points: 40)
      expect(customer.point_lots.fefo.pluck(:remaining_points)).to eq([ 0, 40 ])
      expect_balance_matches_lots(customer)
    end

    it "減らした分は元のロットへ戻り、有効期限は延びない" do
      customer = build_customer(balance: 0)
      early = grant(customer, 300, expires_on: Date.current + 10)
      late = grant(customer, 200, expires_on: Date.current + 100)
      order = create_order(customer: customer, used_points: 300)

      order.update!(used_points: 100)
      # 期限の近い消費分から戻るため、early に200pt戻り新規ロットは作らない
      expect([ early.reload.remaining_points, late.reload.remaining_points ]).to eq([ 200, 200 ])
      expect(customer.point_lots.where(source_kind: "refunded")).to be_empty
      expect_balance_matches_lots(customer)

      # 一部返還後のキャンセルでも同じ消費分を二重に戻さない
      order.cancel!
      expect(customer.reload.point_balance).to eq(500)
      expect([ early.reload.remaining_points, late.reload.remaining_points ]).to eq([ 300, 200 ])
      expect_balance_matches_lots(customer)
    end

    it "追加利用の消費内訳も記録され、減らすと元のロットへ戻る" do
      customer = build_customer(balance: 0)
      early = grant(customer, 30, expires_on: Date.current + 10)
      late = grant(customer, 50, expires_on: Date.current + 100)
      order = create_order(customer: customer, used_points: 10)

      order.update!(used_points: 40)
      redeemed = PointTransaction.where(order_id: order.id, kind: "redeemed").order(:id)
      expect(redeemed.last.point_lot_consumptions.map { |c| [ c.point_lot_id, c.points ] })
        .to eq([ [ early.id, 20 ], [ late.id, 10 ] ])

      order.update!(used_points: 0)
      expect(customer.reload.point_balance).to eq(80)
      expect([ early.reload.remaining_points, late.reload.remaining_points ]).to eq([ 30, 50 ])
      expect(customer.point_lots.where(source_kind: "refunded")).to be_empty
      expect_balance_matches_lots(customer)
    end

    it "期限切れ残高は追加利用の原資にならず、失敗時は失効も巻き戻る" do
      customer = build_customer(balance: 0)
      grant(customer, 100, expires_on: Date.current - 1)
      grant(customer, 50, expires_on: Date.current + 100)
      order = create_order(customer: customer, used_points: 0)

      expect(order.update(used_points: 60)).to be(false)
      expect(order.errors[:used_points]).to be_present
      expect(order.reload.used_points).to eq(0)
      expect(customer.reload.point_balance).to eq(150)
      expect(customer.point_lots.fefo.pluck(:remaining_points)).to eq([ 100, 50 ])
    end
  end
end
