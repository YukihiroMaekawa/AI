# frozen_string_literal: true

require "rails_helper"

# 返品の在庫戻しの複合条件（C2相当）: 在庫行の有無 × 賞味期限
# （期限切れ／当日／未来／なし）× 引当済み数の状態の組み合わせを固定する。
# 基本の検証は return_restocker_spec が担う。
RSpec.describe "Shipping::ReturnRestocker combinations" do
  # 注文を作成→引当→箱割り→検品→出庫→返品登録まで進め、返品レコードを返す
  def ship_and_return(order_number:, lines:)
    order = Order.new(
      payment_method: "credit_card",
      customer: customers(:cus_one),
      order_number: order_number,
      recipient_name: "テスト太郎",
      recipient_address: "東京都千代田区1-1-1",
      delivery_date: Date.new(2026, 12, 20),
      status: "pending"
    )
    lines.each { |product, quantity| order.order_lines.build(product_variant: product_variant_of(product), quantity: quantity) }
    order.save!
    Orders::OrderAllocator::Allocate.new(order, warehouse: warehouses(:main)).call
    Shipping::BoxPacker.new(order).call
    order.allocations.update_all(inspected_at: Time.current)
    box = order.shipment_boxes.first
    Shipping::BoxShipper.new(box).call
    ShipmentReturn.create!(shipment_box: box, return_reason: return_reasons(:defective))
  end

  # メイン倉庫の棚に、指定した賞味期限の在庫を持つ商品を作る。
  # 期限切れ数は明示的に0にする（出庫後に期限が切れたロットの再現で、
  # 出庫時点では引当可能だった状態。戻し時の即時反映を検証する）
  def stocked(code:, quantity:, expiry_date:)
    data = create_stocked_product(code: code, quantity: quantity, shelf: shelves(:a002_001))
    data[:stock].update!(expiry_date: expiry_date, expired_quantity: 0)
    data
  end

  it "reflects expired quantities immediately for existing lots of every expiry kind" do
    travel_to Date.new(2026, 12, 10) do
      past = stocked(code: "SKU-RST-EXP-PAST", quantity: 5, expiry_date: Date.new(2026, 12, 9))
      today = stocked(code: "SKU-RST-EXP-TODAY", quantity: 5, expiry_date: Date.new(2026, 12, 10))
      future = stocked(code: "SKU-RST-EXP-FUTURE", quantity: 5, expiry_date: Date.new(2026, 12, 11))
      no_expiry = stocked(code: "SKU-RST-EXP-NONE", quantity: 5, expiry_date: nil)
      record = ship_and_return(
        order_number: "ORD-RST-C01",
        lines: [ past, today, future, no_expiry ].map { |data| [ data[:product], 3 ] }
      )

      Shipping::ReturnRestocker.new(record).call

      # 期限切れロットは残数＋戻し分全量が期限切れ数になり、引当対象から外れる
      expect(past[:stock].reload.quantity).to eq(5)
      expect(past[:stock].expired_quantity).to eq(5)
      expect(past[:stock].allocatable_quantity).to eq(0)
      # 当日・未来・期限なしは期限切れ数0のまま全量引当可能
      [ today, future, no_expiry ].each do |data|
        expect(data[:stock].reload.quantity).to eq(5)
        expect(data[:stock].expired_quantity).to eq(0)
        expect(data[:stock].allocatable_quantity).to eq(5)
      end

      # 日次ワーカーの再計算でも同じ結果になる（冪等）
      Inventory::ExpiredStockRefresher.call
      expect(past[:stock].reload.expired_quantity).to eq(5)
    end
  end

  it "recreates missing lots for every expiry kind with a fresh lot number" do
    travel_to Date.new(2026, 12, 10) do
      past = stocked(code: "SKU-RST-MIS-PAST", quantity: 3, expiry_date: Date.new(2026, 12, 9))
      today = stocked(code: "SKU-RST-MIS-TODAY", quantity: 3, expiry_date: Date.new(2026, 12, 10))
      future = stocked(code: "SKU-RST-MIS-FUTURE", quantity: 3, expiry_date: Date.new(2026, 12, 11))
      no_expiry = stocked(code: "SKU-RST-MIS-NONE", quantity: 3, expiry_date: nil)
      all = [ past, today, future, no_expiry ]
      record = ship_and_return(
        order_number: "ORD-RST-C02",
        lines: all.map { |data| [ data[:product], 3 ] }
      )
      # 元のロット行が無い状態を再現する（賞味期限が変わり、元の期限の行が消えた）
      all.each { |data| data[:stock].update!(expiry_date: Date.new(2027, 3, 31)) }

      Shipping::ReturnRestocker.new(record).call

      expectations = [
        [ past, Date.new(2026, 12, 9), 3 ],
        [ today, Date.new(2026, 12, 10), 0 ],
        [ future, Date.new(2026, 12, 11), 0 ],
        [ no_expiry, nil, 0 ]
      ]
      expectations.each do |data, expiry_date, expired_quantity|
        recreated = Stock.lot_for(product_variant_id: data[:product].id,
                                  shelf_id: shelves(:a002_001).id,
                                  expiry_date: expiry_date)
        expect(recreated).to be_present
        expect(recreated.id).not_to eq(data[:stock].id)
        expect(recreated.quantity).to eq(3)
        expect(recreated.allocated_quantity).to eq(0)
        expect(recreated.expired_quantity).to eq(expired_quantity)
        expect(recreated.lot_number).to be_present
        # 期限が変わった元の行には触らない
        expect(data[:stock].reload.quantity).to eq(0)
      end
    end
  end

  it "preserves every allocated-quantity state of existing lots" do
    travel_to Date.new(2026, 12, 10) do
      zero = stocked(code: "SKU-RST-ALLOC-ZERO", quantity: 3, expiry_date: nil)
      positive = stocked(code: "SKU-RST-ALLOC-POS", quantity: 10,
                         expiry_date: Date.new(2026, 12, 11))
      below = stocked(code: "SKU-RST-ALLOC-BELOW", quantity: 10,
                      expiry_date: Date.new(2026, 12, 9))
      record = ship_and_return(
        order_number: "ORD-RST-C03",
        lines: [ [ zero[:product], 3 ], [ positive[:product], 3 ], [ below[:product], 3 ] ]
      )
      # 引当済み数あり／廃棄で在庫数が引当済み数を下回った状態を再現する
      positive[:stock].update!(allocated_quantity: 4)
      below[:stock].allow_quantity_below_allocated = true
      below[:stock].update!(quantity: 2, allocated_quantity: 7)

      Shipping::ReturnRestocker.new(record).call

      # 在庫数0のロットへ全量戻る
      expect(zero[:stock].reload.quantity).to eq(3)
      expect(zero[:stock].allocated_quantity).to eq(0)
      # 引当済み数は変えず、在庫数だけ増える
      expect(positive[:stock].reload.quantity).to eq(10)
      expect(positive[:stock].allocated_quantity).to eq(4)
      expect(positive[:stock].expired_quantity).to eq(0)
      # 下回ったままのロットへも戻せて、期限切れ数は戻し後の全量になる
      expect(below[:stock].reload.quantity).to eq(5)
      expect(below[:stock].allocated_quantity).to eq(7)
      expect(below[:stock].expired_quantity).to eq(5)
      expect(below[:stock].allocatable_quantity).to eq(0)
    end
  end
end
