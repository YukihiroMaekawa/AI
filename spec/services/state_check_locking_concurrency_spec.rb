# frozen_string_literal: true

require "rails_helper"

# 状態チェックが排他の外にある問題の回帰テスト。
# 同じ対象への操作が同時に2件来ても（二重クリック・API再送）、
# 成功するのは1件だけで、在庫・箱・売上などが二重に動かないことを確認する。
# スレッドから互いのコミットが見える必要があるため、トランザクション
# フィクスチャは使わず、作ったレコードは after で片付ける。
RSpec.describe "state check locking under concurrency" do
  self.use_transactional_tests = false

  before { @suffix = SecureRandom.hex(4).upcase }

  after do
    order_ids = Order.where("order_number LIKE ?", "CONC-#{@suffix}%").ids
    box_ids = ShipmentBox.where(order_id: order_ids).ids
    run_ids = ShipmentBox.where(id: box_ids).pluck(:packing_run_id).compact
    SalesRecord.where(order_id: order_ids).delete_all
    PointTransaction.where(order_id: order_ids).delete_all
    ShipmentReturn.where(shipment_box_id: box_ids).delete_all
    ShipmentBoxItem.where(shipment_box_id: box_ids).delete_all
    ShipmentBox.where(id: box_ids).delete_all
    PackingRun.where(id: run_ids).delete_all
    Allocation.joins(:order_line).where(order_lines: { order_id: order_ids }).delete_all
    OrderLine.where(order_id: order_ids).delete_all
    Order.where(id: order_ids).delete_all
    schedule_ids = InboundSchedule.where("schedule_number LIKE ?", "CONC-#{@suffix}%").ids
    InboundScheduleLine.where(inbound_schedule_id: schedule_ids).delete_all
    InboundSchedule.where(id: schedule_ids).delete_all
    product_ids = Product.where("code LIKE ?", "CONC-#{@suffix}%").ids
    variant_ids = ProductVariant.where(product_id: product_ids).ids
    Stock.where(product_variant_id: variant_ids).delete_all
    ProductVariantStock.where(product_variant_id: variant_ids).delete_all
    ProductRegistry.where(product_variant_id: variant_ids).delete_all
    ProductVariant.where(id: variant_ids).delete_all
    Product.where(id: product_ids).delete_all
    customer_ids = Customer.where("code LIKE ?", "CONC-#{@suffix}%").ids
    PointLot.where(customer_id: customer_ids).delete_all
    PointTransaction.where(customer_id: customer_ids).delete_all
    Customer.where(id: customer_ids).delete_all
  end

  # 2スレッドで同じ操作を同時に実行し、結果（[:ok] / [:error, 例外クラス]）を返す。
  # prepare は各スレッドで開始前に実行され（対象の読み込みなど）、
  # 両スレッドが読み込みを終えてから一斉に operation を実行する
  def run_concurrently(prepare:, operation:)
    ready = Queue.new
    go = Queue.new
    threads = 2.times.map do
      Thread.new do
        ActiveRecord::Base.connection_pool.with_connection do
          context = prepare.call
          ready << true
          go.pop
          begin
            operation.call(context)
            [ :ok ]
          rescue StandardError => e
            [ :error, e.class ]
          end
        end
      end
    end
    2.times { ready.pop }
    2.times { go << true }
    threads.map(&:value)
  end

  def build_product(quantity: 100)
    product = create_product(code: "CONC-#{@suffix}-P", name: "並行テスト商品",
                              category: "テスト", weight_grams: 100, packing_type: "small")
    stock = Stock.create!(product_variant: product, shelf: shelves(:a001_001), quantity: quantity)
    [ product, stock ]
  end

  def build_order(product, quantity: 3)
    # ポイントロット・残高がフィクスチャ顧客を汚さないよう専用顧客を使う
    customer = Customer.create!(code: "CONC-#{@suffix}-CUS", name: "並行テスト顧客")
    create_order_with_line(order_number: "CONC-#{@suffix}-ORD", product: product,
                           quantity: quantity, customer: customer)
  end

  it "allocating the same order concurrently succeeds only once" do
    product, stock = build_product
    order = build_order(product)

    results = run_concurrently(
      prepare: -> { Order.find(order.id) },
      operation: ->(loaded) { Orders::OrderAllocator::Allocate.new(loaded, warehouse: warehouses(:main)).call }
    )

    expect(results.count([ :ok ])).to eq(1)
    expect(results).to include([ :error, Orders::OrderAllocator::InvalidStatus ])
    expect(order.reload).to be_allocated
    expect(Allocation.joins(:order_line).where(order_lines: { order_id: order.id }).sum(:quantity)).to eq(3)
    expect(stock.reload.allocated_quantity).to eq(3)
  end

  it "packing the same order concurrently succeeds only once" do
    product, _stock = build_product
    order = build_order(product)
    Orders::OrderAllocator::Allocate.new(order, warehouse: warehouses(:main)).call

    results = run_concurrently(
      prepare: -> { Order.find(order.id) },
      operation: ->(loaded) { Shipping::BoxPacker.new(loaded).call }
    )

    expect(results.count([ :ok ])).to eq(1)
    expect(results).to include([ :error, Shipping::BoxPacker::InvalidStatus ])
    expect(order.reload).to be_packed
    expect(ShipmentBox.where(order_id: order.id).count).to eq(1)
  end

  it "shipping the same box concurrently decrements stock only once" do
    product, stock = build_product
    order = build_order(product)
    Orders::OrderAllocator::Allocate.new(order, warehouse: warehouses(:main)).call
    Shipping::BoxPacker.new(order.reload).call
    order.allocations.update_all(inspected_at: Time.current)
    box = ShipmentBox.find_by!(order_id: order.id)

    results = run_concurrently(
      prepare: -> { ShipmentBox.find(box.id) },
      operation: ->(loaded) { Shipping::BoxShipper.new(loaded).call }
    )

    expect(results.count([ :ok ])).to eq(1)
    expect(results).to include([ :error, Shipping::BoxShipper::NotPacked ])
    expect(box.reload.status).to eq("shipped")
    expect(stock.reload.quantity).to eq(97)
    expect(stock.allocated_quantity).to eq(0)
    expect(order.reload).to be_shipped
  end

  it "registering a return for the same box concurrently succeeds only once" do
    product, _stock = build_product
    order = build_order(product)
    Orders::OrderAllocator::Allocate.new(order, warehouse: warehouses(:main)).call
    Shipping::BoxPacker.new(order.reload).call
    order.allocations.update_all(inspected_at: Time.current)
    box = ShipmentBox.find_by!(order_id: order.id)
    Shipping::BoxShipper.new(box).call
    reason = ReturnReason.first || ReturnReason.create!(code: "conc", label: "並行テスト")

    results = run_concurrently(
      prepare: lambda {
        ShipmentReturn.new(shipment_box: ShipmentBox.find(box.id), return_reason: reason)
      },
      operation: ->(record) { raise "invalid return" unless record.save }
    )

    expect(results.count([ :ok ])).to eq(1)
    expect(ShipmentReturn.where(shipment_box_id: box.id).count).to eq(1)
    expect(box.reload.status).to eq("returned")
    expect(order.reload).to be_fully_returned
  end

  it "receiving the same inbound schedule concurrently adds stock only once" do
    product, stock = build_product(quantity: 10)
    schedule = InboundSchedule.new(
      schedule_number: "CONC-#{@suffix}-INB", supplier: suppliers(:sup_one),
      warehouse: warehouses(:main), scheduled_date: Date.new(2026, 12, 20)
    )
    schedule.inbound_schedule_lines.build(product_variant: product_variant_of(product), quantity: 5)
    schedule.save!
    line_id = schedule.inbound_schedule_lines.first.id

    results = run_concurrently(
      prepare: -> { InboundSchedule.find(schedule.id) },
      operation: lambda { |loaded|
        Inbound::InboundReceiver::Receive.new(loaded).call(line_id => shelves(:a001_001).id)
      }
    )

    expect(results.count([ :ok ])).to eq(1)
    expect(results).to include([ :error, Inbound::InboundReceiver::InvalidStatus ])
    expect(schedule.reload).to be_received
    expect(stock.reload.quantity).to eq(15)
  end

  it "cancelling the same inbound schedule concurrently subtracts stock only once" do
    product, stock = build_product(quantity: 10)
    schedule = InboundSchedule.new(
      schedule_number: "CONC-#{@suffix}-INB", supplier: suppliers(:sup_one),
      warehouse: warehouses(:main), scheduled_date: Date.new(2026, 12, 20)
    )
    schedule.inbound_schedule_lines.build(product_variant: product_variant_of(product), quantity: 5)
    schedule.save!
    line_id = schedule.inbound_schedule_lines.first.id
    Inbound::InboundReceiver::Receive.new(schedule).call(line_id => shelves(:a001_001).id)
    expect(stock.reload.quantity).to eq(15)

    results = run_concurrently(
      prepare: -> { InboundSchedule.find(schedule.id) },
      operation: ->(loaded) { Inbound::InboundReceiver::Cancel.new(loaded).call }
    )

    expect(results.count([ :ok ])).to eq(1)
    expect(results).to include([ :error, Inbound::InboundReceiver::InvalidStatus ])
    expect(schedule.reload).to be_pending
    expect(stock.reload.quantity).to eq(10)
  end
end
