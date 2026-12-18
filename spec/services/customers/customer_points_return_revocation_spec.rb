# frozen_string_literal: true

require "rails_helper"

# 返品時の付与取消とランク累計の純額化（C2相当）: お金に準ずるため、
# 返品割合（全量・一部・端数）× 残高（十分・不足・未回収の相殺）×
# 返品取消（復元）× まとめ出荷 × ランク累計の組み合わせを固定する。
RSpec.describe "Customers::CustomerPoints return revocation" do
  def build_customer(balance: 0)
    Customer.create!(code: "CUS-RV-#{SecureRandom.hex(2).upcase}",
                     name: "返品ポイント顧客", point_balance: balance)
  end

  def build_order(customer:, used_points: 0, quantity: 2, product: products(:one))
    order = Order.new(
      payment_method: "credit_card",
      customer: customer, used_points: used_points,
      order_number: "ORD-RV-#{SecureRandom.hex(3).upcase}",
      recipient_name: "返品太郎", recipient_address: "東京都千代田区1-1-1",
      delivery_date: Date.current + 7, status: "pending"
    )
    order.order_lines.build(product_variant: product_variant_of(product), quantity: quantity)
    order.save!
    order
  end

  # 税抜91円・税率10%で1個税込100円。ランク1の還元率1%で1個1ptになる
  def stocked_product(code:, price: 91, volume_rate: nil)
    create_stocked_product(code: code, quantity: 100, price: price, tax_rate: 10,
                           shelf: shelves(:a001_001), volume_rate: volume_rate)[:product]
  end

  def pack_and_ship(order)
    Orders::OrderAllocator::Allocate.new(order, warehouse: warehouses(:main)).call
    Shipping::BoxPacker.new(order.reload).call
    order.allocations.update_all(inspected_at: Time.current)
    boxes = order.reload.shipment_boxes.ordered.to_a
    boxes.each { |box| Shipping::BoxShipper.new(box).call }
    boxes
  end

  # 残高を使い切るための注文（価格設定済み商品でポイント割引上限内にする）
  def spend_order(customer:, used_points:, code:)
    build_order(customer: customer, used_points: used_points, quantity: 1,
                product: stocked_product(code: code))
  end

  def return_box(box)
    ShipmentReturn.create!(shipment_box: box, return_reason: return_reasons(:defective))
  end

  def transactions_for(order)
    PointTransaction.where(order_number: order.order_number).order(:id)
  end

  def lots_total(customer)
    customer.point_lots.sum(:remaining_points)
  end

  it "revokes all earned points on a full return and restores them on return cancellation" do
    customer = build_customer
    order = build_order(customer: customer, quantity: 4,
                        product: stocked_product(code: "RV-FULL"))
    box = pack_and_ship(order).sole
    expect(customer.reload.point_balance).to eq(4)

    record = return_box(box)

    expect(order.reload.status).to eq("fully_returned")
    expect(customer.reload.point_balance).to eq(0)
    expect(customer.point_revocation_debt).to eq(0)
    expect(lots_total(customer)).to eq(0)
    expect(transactions_for(order).map(&:kind)).to eq(%w[earned revoked])
    expect(transactions_for(order).last.points).to eq(4)
    expect(transactions_for(order).last.balance_after).to eq(0)
    expect(transactions_for(order).last.signed_points).to eq(-4)

    record.destroy!

    expect(order.reload.status).to eq("shipped")
    expect(customer.reload.point_balance).to eq(4)
    expect(lots_total(customer)).to eq(4)
    expect(transactions_for(order).map(&:kind))
      .to eq(%w[earned revoked revocation_restored])
    restored_lot = customer.point_lots.available.sole
    expect(restored_lot.source_kind).to eq("revocation_restored")
    expect(restored_lot.expires_on).to eq(PointLot.expires_on_for(Date.current))
  end

  it "revokes in proportion to the returned line amount, not the quantity" do
    customer = build_customer
    expensive = stocked_product(code: "RV-AMT-A", price: 910, volume_rate: 60)
    cheap = stocked_product(code: "RV-AMT-B", price: 91, volume_rate: 60)
    order = build_order(customer: customer, quantity: 1, product: expensive)
    order.order_lines.create!(product_variant: cheap, quantity: 1)
    boxes = pack_and_ship(order)
    expect(boxes.size).to eq(2)
    # 税込1,001円 + 100円 = 1,101円 × 1% = 11pt
    expect(customer.reload.point_balance).to eq(11)

    expensive_box = boxes.find do |box|
      box.items.any? { |item| item.allocation.order_line.product_variant == expensive }
    end
    return_box(expensive_box)

    # 明細金額比 910 / 1,001 で floor(11 × 910 / 1,001) = 10pt 取消
    expect(order.reload.status).to eq("partially_returned")
    expect(customer.reload.point_balance).to eq(1)
    expect(transactions_for(order).last.kind).to eq("revoked")
    expect(transactions_for(order).last.points).to eq(10)

    return_box((boxes - [ expensive_box ]).sole)
    expect(customer.reload.point_balance).to eq(0)
    expect(transactions_for(order).where(kind: "revoked").sum(:points)).to eq(11)
  end

  it "keeps rounding consistent across split returns and cancellations" do
    customer = build_customer
    # 税抜61円×3個 = 税込201円 × 1% = 2pt。容積率60で1個ずつ3箱になる
    order = build_order(customer: customer, quantity: 3,
                        product: stocked_product(code: "RV-ROUND", price: 61, volume_rate: 60))
    boxes = pack_and_ship(order)
    expect(boxes.size).to eq(3)
    expect(customer.reload.point_balance).to eq(2)

    first = return_box(boxes[0])
    # floor(2 × 1/3) = 0pt のため取消は発生しない
    expect(customer.reload.point_balance).to eq(2)
    expect(transactions_for(order).map(&:kind)).to eq(%w[earned])

    second = return_box(boxes[1])
    # floor(2 × 2/3) = 1pt
    expect(customer.reload.point_balance).to eq(1)

    return_box(boxes[2])
    expect(customer.reload.point_balance).to eq(0)
    expect(transactions_for(order).where(kind: "revoked").sum(:points)).to eq(2)

    second.destroy!
    # 返品2箱に戻ると目標1ptで1pt復元する
    expect(customer.reload.point_balance).to eq(1)
    first.destroy!
    # 返品1箱では目標0ptで残り1ptも復元する
    expect(customer.reload.point_balance).to eq(2)
    expect(transactions_for(order).where(kind: "revocation_restored").sum(:points)).to eq(2)
  end

  it "records the shortfall as debt when the balance is insufficient and offsets future earnings" do
    customer = build_customer
    order = build_order(customer: customer, quantity: 4,
                        product: stocked_product(code: "RV-DEBT"))
    box = pack_and_ship(order).sole
    expect(customer.reload.point_balance).to eq(4)

    # 付与分を使い切ってから全返品する
    spend_order(customer: customer, used_points: 4, code: "RV-SPEND-#{SecureRandom.hex(2).upcase}")
    expect(customer.reload.point_balance).to eq(0)

    return_box(box)
    expect(customer.reload.point_balance).to eq(0)
    expect(customer.point_revocation_debt).to eq(4)
    revoked = transactions_for(order).last
    expect(revoked.kind).to eq("revoked")
    expect(revoked.points).to eq(4)
    expect(revoked.balance_after).to eq(0)
    expect(revoked.reason).to include("未回収")

    # 次の付与3ptは未回収分と相殺され、残高は増えない
    next_order = build_order(customer: customer, quantity: 3,
                             product: stocked_product(code: "RV-DEBT-NEXT"))
    pack_and_ship(next_order)
    expect(customer.reload.point_balance).to eq(0)
    expect(customer.point_revocation_debt).to eq(1)
    expect(lots_total(customer)).to eq(0)
    earned = transactions_for(next_order).sole
    expect(earned.points).to eq(3)
    expect(earned.balance_after).to eq(0)
    expect(earned.reason).to include("相殺")

    # さらに付与2ptで未回収分を解消し、残り1ptだけ残高へ入る
    third_order = build_order(customer: customer, quantity: 2,
                              product: stocked_product(code: "RV-DEBT-THIRD"))
    pack_and_ship(third_order)
    expect(customer.reload.point_balance).to eq(1)
    expect(customer.point_revocation_debt).to eq(0)
    expect(lots_total(customer)).to eq(1)
  end

  it "offsets debt with refunds and manual increases" do
    customer = build_customer
    order = build_order(customer: customer, quantity: 4,
                        product: stocked_product(code: "RV-OFFSET"))
    box = pack_and_ship(order).sole
    customer.reload
    pending = spend_order(customer: customer, used_points: 4, code: "RV-SPEND-#{SecureRandom.hex(2).upcase}")
    return_box(box)
    expect(customer.reload.point_revocation_debt).to eq(4)

    # キャンセル返還4ptは未回収分と相殺され、残高は戻らない
    pending.cancel!
    expect(customer.reload.point_balance).to eq(0)
    expect(customer.point_revocation_debt).to eq(0)
    refunded = transactions_for(pending).last
    expect(refunded.kind).to eq("refunded")
    expect(refunded.balance_after).to eq(0)
    expect(refunded.reason).to include("相殺")
  end

  it "offsets debt with a manual increase before crediting the balance" do
    customer = build_customer
    order = build_order(customer: customer, quantity: 4,
                        product: stocked_product(code: "RV-MANUAL"))
    box = pack_and_ship(order).sole
    customer.reload
    spend_order(customer: customer, used_points: 4, code: "RV-SPEND-#{SecureRandom.hex(2).upcase}")
    return_box(box)
    expect(customer.reload.point_revocation_debt).to eq(4)

    Customers::CustomerPoints::Adjust.call(customer, direction: "increase", points: 6,
                                           reason: "補償")
    expect(customer.reload.point_balance).to eq(2)
    expect(customer.point_revocation_debt).to eq(0)
    expect(lots_total(customer)).to eq(2)
    adjustment = customer.point_transactions.where(kind: "manual_increase").sole
    expect(adjustment.points).to eq(6)
    expect(adjustment.balance_after).to eq(2)
    expect(adjustment.reason).to include("補償")
    expect(adjustment.reason).to include("相殺")
  end

  it "restores correctly after the debt was partly offset" do
    customer = build_customer
    order = build_order(customer: customer, quantity: 4,
                        product: stocked_product(code: "RV-RESTORE"))
    box = pack_and_ship(order).sole
    customer.reload
    spend_order(customer: customer, used_points: 4, code: "RV-SPEND-#{SecureRandom.hex(2).upcase}")
    record = return_box(box)
    expect(customer.reload.point_revocation_debt).to eq(4)

    # 手動追加1ptで未回収分を一部返済してから返品を取り消す
    Customers::CustomerPoints::Adjust.call(customer, direction: "increase", points: 1)
    expect(customer.reload.point_revocation_debt).to eq(3)

    record.destroy!

    # 復元4ptのうち3ptは未回収分の解消、残り1ptが残高へ戻る
    expect(customer.reload.point_balance).to eq(1)
    expect(customer.point_revocation_debt).to eq(0)
    expect(lots_total(customer)).to eq(1)
    restored = transactions_for(order).last
    expect(restored.kind).to eq("revocation_restored")
    expect(restored.points).to eq(4)
    expect(restored.balance_after).to eq(1)
  end

  it "revokes the returned share immediately when earning after a pre-completion return" do
    customer = build_customer
    order = build_order(customer: customer, quantity: 2,
                        product: stocked_product(code: "RV-PRE", volume_rate: 60))
    Orders::OrderAllocator::Allocate.new(order, warehouse: warehouses(:main)).call
    Shipping::BoxPacker.new(order.reload).call
    order.allocations.update_all(inspected_at: Time.current)
    boxes = order.reload.shipment_boxes.ordered.to_a

    Shipping::BoxShipper.new(boxes.first).call
    return_box(boxes.first)
    expect(customer.reload.point_balance).to eq(0)
    expect(transactions_for(order)).to be_empty

    Shipping::BoxShipper.new(boxes.last).call

    # 付与2ptのうち返品済み半分1ptを即座に取り消す
    expect(order.reload.status).to eq("partially_returned")
    expect(order.earned_points).to eq(2)
    expect(customer.reload.point_balance).to eq(1)
    expect(transactions_for(order).map(&:kind)).to eq(%w[earned revoked])
  end

  it "revokes each member order of a consolidated shipment and restores on cancellation" do
    customer_a = build_customer
    customer_b = build_customer
    product = stocked_product(code: "RV-CONSOLIDATED")
    order_a = build_order(customer: customer_a, quantity: 2, product: product)
    order_b = build_order(customer: customer_b, quantity: 3, product: product)
    [ order_a, order_b ].each do |order|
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

    record = return_box(box)
    expect(customer_a.reload.point_balance).to eq(0)
    expect(customer_b.reload.point_balance).to eq(0)
    expect(transactions_for(order_a).map(&:kind)).to eq(%w[earned revoked])
    expect(transactions_for(order_b).map(&:kind)).to eq(%w[earned revoked])

    record.destroy!
    expect(customer_a.reload.point_balance).to eq(2)
    expect(customer_b.reload.point_balance).to eq(3)
  end

  it "consumes lots FEFO on revocation" do
    customer = build_customer
    Customers::CustomerPoints::Adjust.call(customer, direction: "increase", points: 10)
    manual_lot = customer.point_lots.sole
    manual_lot.update_columns(expires_on: Date.current + 30)

    order = build_order(customer: customer, quantity: 4,
                        product: stocked_product(code: "RV-FEFO"))
    box = pack_and_ship(order).sole
    expect(customer.reload.point_balance).to eq(14)

    return_box(box)

    # 期限の早い手動追加ロットから先に消費する
    expect(customer.reload.point_balance).to eq(10)
    expect(manual_lot.reload.remaining_points).to eq(6)
    expect(lots_total(customer)).to eq(10)
  end

  it "does not revoke twice when reconciled again" do
    customer = build_customer
    order = build_order(customer: customer, quantity: 4,
                        product: stocked_product(code: "RV-IDEMPOTENT"))
    box = pack_and_ship(order).sole
    return_box(box)
    expect(customer.reload.point_balance).to eq(0)

    Customers::CustomerPoints::ReconcileReturnRevocation.call(order.reload)

    expect(customer.reload.point_balance).to eq(0)
    expect(customer.point_revocation_debt).to eq(0)
    expect(transactions_for(order).map(&:kind)).to eq(%w[earned revoked])
  end


  it "deducts what it can and records only the remainder as debt" do
    customer = build_customer
    order = build_order(customer: customer, quantity: 4,
                        product: stocked_product(code: "RV-PARTIAL-DEBT"))
    box = pack_and_ship(order).sole
    customer.reload
    spend_order(customer: customer, used_points: 2, code: "RV-SPEND-PARTIAL")
    expect(customer.reload.point_balance).to eq(2)

    record = return_box(box)
    expect(customer.reload.point_balance).to eq(0)
    expect(customer.point_revocation_debt).to eq(2)
    expect(lots_total(customer)).to eq(0)

    # 未回収分があるまま返品を取り消すと、復元は未回収分の解消と
    # 残高への戻しに分かれる
    record.destroy!
    expect(customer.reload.point_balance).to eq(2)
    expect(customer.point_revocation_debt).to eq(0)
    expect(lots_total(customer)).to eq(2)
  end

  it "restores by clearing only the debt when nothing was deducted" do
    customer = build_customer
    order = build_order(customer: customer, quantity: 4,
                        product: stocked_product(code: "RV-DEBT-ONLY"))
    box = pack_and_ship(order).sole
    customer.reload
    spend_order(customer: customer, used_points: 4, code: "RV-SPEND-ALL")
    record = return_box(box)
    expect(customer.reload.point_revocation_debt).to eq(4)

    record.destroy!
    expect(customer.reload.point_balance).to eq(0)
    expect(customer.point_revocation_debt).to eq(0)
    expect(lots_total(customer)).to eq(0)
    expect(transactions_for(order).last.kind).to eq("revocation_restored")
  end

  it "does nothing for an order that earned no points" do
    customer = build_customer
    # 価格未設定の商品は付与されず、返品しても取消は発生しない
    product = create_stocked_product(code: "RV-UNPRICED", quantity: 10,
                                    shelf: shelves(:a001_001))[:product]
    order = build_order(customer: customer, quantity: 1, product: product)
    box = pack_and_ship(order).sole
    expect(order.reload.earned_points).to eq(0)

    return_box(box)
    expect(customer.reload.point_balance).to eq(0)
    expect(customer.point_revocation_debt).to eq(0)
    expect(transactions_for(order)).to be_empty
  end

  it "offsets only part of a refund when the debt is smaller" do
    customer = build_customer
    order = build_order(customer: customer, quantity: 2,
                        product: stocked_product(code: "RV-REFUND-PARTIAL"))
    box = pack_and_ship(order).sole
    customer.reload
    pending = spend_order(customer: customer, used_points: 2, code: "RV-SPEND-REFUND")
    # 残高2ptを別注文で使い切ってから返品し、未回収2ptを作る
    return_box(box)
    expect(customer.reload.point_revocation_debt).to eq(2)

    Customers::CustomerPoints::Adjust.call(customer, direction: "increase", points: 1)
    expect(customer.reload.point_revocation_debt).to eq(1)

    pending.cancel!
    # 返還2ptのうち1ptが未回収分と相殺され、1ptが残高へ戻る
    expect(customer.reload.point_balance).to eq(1)
    expect(customer.point_revocation_debt).to eq(0)
    expect(lots_total(customer)).to eq(1)
  end

  describe "rank cumulative amount net of returns" do
    it "deducts returned amounts and restores them on return cancellation" do
      customer = build_customer
      # 税抜50,000円×2個 = 税込110,000円。容積率60で1個ずつ2箱
      order = build_order(customer: customer, quantity: 2,
                          product: stocked_product(code: "RV-RANK", price: 50_000,
                                                   volume_rate: 60))
      boxes = pack_and_ship(order)
      expect(customer.reload.cumulative_purchase_amount).to eq(110_000)
      expect(customer.rank).to eq(2)
      # ランク2（2%）で2,200pt付与
      expect(customer.point_balance).to eq(2_200)

      first = return_box(boxes.first)
      expect(customer.reload.cumulative_purchase_amount).to eq(55_000)
      expect(customer.rank).to eq(1)
      expect(customer.point_balance).to eq(1_100)

      return_box(boxes.last)
      expect(customer.reload.cumulative_purchase_amount).to eq(0)
      expect(customer.point_balance).to eq(0)

      first.destroy!
      expect(customer.reload.cumulative_purchase_amount).to eq(55_000)
      expect(customer.point_balance).to eq(1_100)
    end
  end
end
