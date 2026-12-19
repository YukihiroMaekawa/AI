# frozen_string_literal: true

require "rails_helper"

# 顧客ポイントの複合条件（C2相当）: お金に準ずる残高増減のため、
# 利用（残高との大小・注文ステータス）× キャンセル／削除 × 付与
# （箱数・まとめ出荷・返品の有無）の組み合わせを固定する。
RSpec.describe "Customers::CustomerPoints combinations" do
  def build_customer(balance:, code: "CUS-PT-#{SecureRandom.hex(2).upcase}")
    Customer.create!(code: code, name: "ポイント顧客", point_balance: balance)
  end

  # ポイント利用は金額確定注文のみのため、既定の商品には価格を付ける
  # （税抜1,000円・税率10%で3個税込3,300円が上限の基準になる）
  def priced_product
    product_variants(:one).tap { |product| product.update!(price: 1000, tax_rate: 10) if product.price.nil? }
  end

  def build_order(customer:, used_points: 0, quantity: 3, status: "pending",
                  number: "ORD-PT-#{SecureRandom.hex(3).upcase}", product: priced_product)
    order = Order.new(
      payment_method: "credit_card",
      customer: customer, used_points: used_points, order_number: number,
      recipient_name: "ポイント太郎", recipient_address: "東京都千代田区1-1-1",
      delivery_date: Date.new(2026, 12, 20), status: status
    )
    order.order_lines.build(product_variant: product_variant_of(product), quantity: quantity)
    order
  end

  def transactions_for(order)
    PointTransaction.where(order_number: order.order_number).order(:id)
  end

  describe "redeem at order registration" do
    # 残高 × 使用ポイントの大小関係の全組み合わせ
    [
      # [残高, 使用, 登録可否, 登録後残高]
      [ 0, 0, true, 0 ],
      [ 0, 1, false, 0 ],
      [ 10, 0, true, 10 ],
      [ 10, 1, true, 9 ],
      [ 10, 10, true, 0 ],
      [ 10, 11, false, 10 ]
    ].each do |balance, used, ok, after|
      it "balance=#{balance} used=#{used} -> #{ok ? 'redeems' : 'rejects'}, balance #{after}" do
        customer = build_customer(balance: balance)
        order = build_order(customer: customer, used_points: used)

        expect(order.save).to eq(ok)
        expect(customer.reload.point_balance).to eq(after)
        if ok && used.positive?
          tx = transactions_for(order).sole
          expect(tx.kind).to eq("redeemed")
          expect(tx.points).to eq(used)
          expect(tx.balance_after).to eq(after)
        else
          expect(transactions_for(order)).to be_empty
        end
        expect(order.errors[:used_points]).to be_present unless ok
      end
    end

    it "rejects negative used points without touching the balance" do
      customer = build_customer(balance: 10)
      order = build_order(customer: customer, used_points: -1)
      expect(order.save).to be_falsey
      expect(customer.reload.point_balance).to eq(10)
      expect(transactions_for(order)).to be_empty
    end

    it "allows using more points than the order quantity" do
      customer = build_customer(balance: 100)
      order = build_order(customer: customer, used_points: 50, quantity: 2)
      expect(order.save).to be_truthy
      expect(customer.reload.point_balance).to eq(50)
    end

    it "rejects used points on an order created as cancelled" do
      customer = build_customer(balance: 10)
      order = build_order(customer: customer, used_points: 5, status: "cancelled")
      expect(order.save).to be_falsey
      expect(customer.reload.point_balance).to eq(10)
      expect(transactions_for(order)).to be_empty
    end

    it "redeems on an order created directly as shipped but does not earn" do
      customer = build_customer(balance: 10)
      order = build_order(customer: customer, used_points: 4, status: "shipped")
      expect(order.save).to be_truthy
      expect(customer.reload.point_balance).to eq(6)
      expect(order.earned_points).to eq(0)
      expect(transactions_for(order).map(&:kind)).to eq(%w[redeemed])
    end

    it "requires a customer" do
      order = build_order(customer: nil)
      expect(order.save).to be_falsey
      expect(order.errors[:customer]).to be_present
    end
  end

  describe "immutability after registration" do
    it "rejects changing the customer, allows used points change while pending" do
      customer = build_customer(balance: 20)
      other = build_customer(balance: 20)
      order = build_order(customer: customer, used_points: 5)
      order.save!

      expect(order.update(customer: other)).to be_falsey
      expect(order.errors[:customer_id]).to be_present
      order.reload
      # 未出荷の間は使用ポイントを変更でき、差分だけ残高から引かれる
      expect(order.update(used_points: 6)).to be_truthy
      expect(customer.reload.point_balance).to eq(14)
      order.reload
      expect(order.update(customer: customer, used_points: 6,
                          recipient_name: "変更太郎")).to be_truthy
      expect(customer.reload.point_balance).to eq(14)
      expect(other.reload.point_balance).to eq(20)
    end
  end

  describe "refund on cancel and destroy" do
    it "refunds used points exactly once on cancel" do
      customer = build_customer(balance: 30)
      order = build_order(customer: customer, used_points: 12)
      order.save!
      expect(customer.reload.point_balance).to eq(18)

      AuditContext.set(channel: "screen", feature: "orders", action: "cancel") do
        order.cancel!
      end

      expect(customer.reload.point_balance).to eq(30)
      expect(order.reload.points_refunded_at).to be_present
      expect(transactions_for(order).map(&:kind)).to eq(%w[redeemed refunded])
      expect(transactions_for(order).last.balance_after).to eq(30)
      refund_log = AuditLog.where(subject_type: "Order", subject_id: order.id)
                           .find { |log| log.field_changes.key?("points_refunded_at") }
      expect(refund_log.field_changes["points_refunded_at"].first).to be_nil
      expect(refund_log.field_changes["points_refunded_at"].last).to be_present

      # キャンセル済みからの再遷移はできず、二重返還も起きない
      expect(order.update(status: "pending")).to be_falsey
      expect(customer.reload.point_balance).to eq(30)
      expect(transactions_for(order).count).to eq(2)
    end

    it "cancel without used points writes no ledger rows" do
      customer = build_customer(balance: 30)
      order = build_order(customer: customer, used_points: 0)
      order.save!
      order.cancel!
      expect(customer.reload.point_balance).to eq(30)
      expect(transactions_for(order)).to be_empty
    end

    it "destroying a pending order refunds and keeps the ledger with the order number" do
      customer = build_customer(balance: 30)
      order = build_order(customer: customer, used_points: 7)
      order.save!
      number = order.order_number

      order.destroy!

      expect(customer.reload.point_balance).to eq(30)
      txs = PointTransaction.where(order_number: number).order(:id)
      expect(txs.map(&:kind)).to eq(%w[redeemed refunded])
      expect(txs.map(&:order_id)).to eq([ nil, nil ])
    end

    it "destroying a cancelled order does not refund twice" do
      customer = build_customer(balance: 30)
      order = build_order(customer: customer, used_points: 7)
      order.save!
      order.cancel!
      order.destroy!
      expect(customer.reload.point_balance).to eq(30)
      expect(PointTransaction.where(order_number: order.order_number).count).to eq(2)
    end
  end

  describe "earn on shipment completion" do
    # 税抜91円・税率10%で1個税込100円。ランク1の還元率1%で1個1ptになる
    def stocked_product(code:, quantity: 100, volume_rate: nil)
      create_stocked_product(code: code, quantity: quantity, price: 91, tax_rate: 10,
                             shelf: shelves(:a001_001), volume_rate: volume_rate)[:product]
    end

    def pack_order(order)
      Orders::OrderAllocator::Allocate.new(order, warehouse: warehouses(:main)).call
      Shipping::BoxPacker.new(order.reload).call
      order.allocations.update_all(inspected_at: Time.current)
      order.reload
    end

    it "earns tax-included total times rank rate when the only box ships, exactly once" do
      customer = build_customer(balance: 10)
      product = stocked_product(code: "PT-EARN-1")
      order = build_order(customer: customer, used_points: 3, quantity: 4, product: product)
      order.save!
      pack_order(order)
      expect(customer.reload.point_balance).to eq(7)

      AuditContext.set(channel: "screen", feature: "orders", action: "ship") do
        Shipping::BoxShipper.new(order.shipment_boxes.sole).call
      end

      expect(order.reload.status).to eq("shipped")
      # 付与基礎はポイント割引後の397円（400円 - 3pt）で1% = 3pt
      expect(order.total_amount).to eq(397)
      expect(order.earned_points).to eq(3)
      expect(customer.reload.point_balance).to eq(10)
      expect(transactions_for(order).map(&:kind)).to eq(%w[redeemed earned])
      expect(transactions_for(order).last.balance_after).to eq(10)
      earn_log = AuditLog.where(subject_type: "Order", subject_id: order.id)
                         .find { |log| log.field_changes.key?("earned_points") }
      expect(earn_log.field_changes["earned_points"]).to eq([ 0, 3 ])
      expect(earn_log.field_changes["points_earned_at"].first).to be_nil
      expect(earn_log.field_changes["points_earned_at"].last).to be_present

      # 状態再計算を繰り返しても二重付与しない
      order.refresh_status_from_boxes!
      Customers::CustomerPoints::Earn.call(order)
      expect(customer.reload.point_balance).to eq(10)
      expect(transactions_for(order).count).to eq(2)
    end

    it "earns only after the last of multiple boxes ships" do
      customer = build_customer(balance: 0)
      product = stocked_product(code: "PT-EARN-2", volume_rate: 60)
      order = build_order(customer: customer, quantity: 2, product: product)
      order.save!
      pack_order(order)
      boxes = order.shipment_boxes.ordered
      expect(boxes.size).to eq(2)

      Shipping::BoxShipper.new(boxes.first).call
      # 一部出荷済みの間はポイントを付与しない
      expect(order.reload.status).to eq("partially_shipped")
      expect(customer.reload.point_balance).to eq(0)
      expect(transactions_for(order)).to be_empty

      Shipping::BoxShipper.new(boxes.last).call
      expect(order.reload.status).to eq("shipped")
      expect(customer.reload.point_balance).to eq(2)
      expect(transactions_for(order).map(&:kind)).to eq(%w[earned])
    end

    it "earns for each member order of a consolidated shipment" do
      customer_a = build_customer(balance: 0)
      customer_b = build_customer(balance: 0)
      product = stocked_product(code: "PT-EARN-3")
      order_a = build_order(customer: customer_a, quantity: 2, product: product)
      order_b = build_order(customer: customer_b, quantity: 3, product: product)
      [ order_a, order_b ].each do |order|
        order.save!
        Orders::OrderAllocator::Allocate.new(order, warehouse: warehouses(:main)).call
      end
      batch = BatchRun.create!(kind: "box_packing", total_count: 2,
                               input: { order_ids: [ order_a.id, order_b.id ] })
      BoxPackingJob.perform_now(batch.id)
      box = ShipmentBox.sole
      box.allocations.update_all(inspected_at: Time.current)

      Shipping::BoxShipper.new(box).call

      expect(customer_a.reload.point_balance).to eq(2)
      expect(customer_b.reload.point_balance).to eq(3)
      expect(transactions_for(order_a).map(&:kind)).to eq(%w[earned])
      expect(transactions_for(order_b).map(&:kind)).to eq(%w[earned])
    end

    it "earns when completion is reached with a returned box, revoking the returned share" do
      customer = build_customer(balance: 0)
      product = stocked_product(code: "PT-EARN-4", volume_rate: 60)
      order = build_order(customer: customer, quantity: 2, product: product)
      order.save!
      pack_order(order)
      boxes = order.shipment_boxes.ordered

      Shipping::BoxShipper.new(boxes.first).call
      ShipmentReturn.create!(shipment_box: boxes.first,
                             return_reason: return_reasons(:defective))
      expect(order.reload.status).to eq("partially_shipped")
      expect(customer.reload.point_balance).to eq(0)

      Shipping::BoxShipper.new(boxes.last).call
      expect(order.reload.status).to eq("partially_returned")
      # 付与2ptのうち返品済み半分1ptは付与直後に取り消す
      expect(customer.reload.point_balance).to eq(1)

      # 出荷完了後の返品でも返品割合に応じて取り消す
      ShipmentReturn.create!(shipment_box: boxes.last,
                             return_reason: return_reasons(:defective))
      expect(order.reload.status).to eq("fully_returned")
      expect(customer.reload.point_balance).to eq(0)
      expect(transactions_for(order).map(&:kind)).to eq(%w[earned revoked revoked])
    end

    it "does not earn on packing cancellation, earns after repacking and shipping" do
      customer = build_customer(balance: 0)
      product = stocked_product(code: "PT-EARN-5")
      order = build_order(customer: customer, quantity: 3, product: product)
      order.save!
      pack_order(order)

      Shipping::BoxUnpacker.new(order.reload).call
      expect(order.reload.status).to eq("allocated")
      expect(customer.reload.point_balance).to eq(0)

      Shipping::BoxPacker.new(order).call
      order.allocations.update_all(inspected_at: Time.current)
      Shipping::BoxShipper.new(order.shipment_boxes.sole).call
      expect(customer.reload.point_balance).to eq(3)
    end

    it "sums quantities across multiple lines" do
      customer = build_customer(balance: 0)
      product_a = stocked_product(code: "PT-EARN-6A")
      product_b = stocked_product(code: "PT-EARN-6B")
      order = build_order(customer: customer, quantity: 2, product: product_a)
      order.order_lines.build(product_variant: product_b, quantity: 5)
      order.save!
      pack_order(order)

      Shipping::BoxShipper.new(order.shipment_boxes.sole).call

      expect(order.reload.earned_points).to eq(7)
      expect(customer.reload.point_balance).to eq(7)
    end
  end
end
