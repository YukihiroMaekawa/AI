# frozen_string_literal: true

require "rails_helper"

RSpec.describe Reports::DashboardStats do
  before do
    @dashboard = Reports::DashboardStats.new
  end

  # 期待値は検証対象と同じクエリで組み立てず、フィクスチャの具体値で固定する
  # （Product.count 同士の比較では、別モデルを数える実装に化けても
  #  フィクスチャ件数が同数だと検出できないため）
  context "stats with only fixtures" do
    let(:stats) { @dashboard.stats }

    it "counts products and stock quantity" do
      expect(stats[:products]).to eq(2)
      expect(stats[:stock_quantity]).to eq(35)
    end

    it "counts orders by status" do
      expect(stats[:pending_orders]).to eq(1)
      expect(stats[:shipped_orders]).to eq(1)
      expect(stats[:allocated_orders]).to eq(0)
    end

    it "counts orders this month and last month" do
      # フィクスチャの注文はすべて当月の作成になる
      expect(stats[:orders_this_month]).to eq(3)
      expect(stats[:orders_last_month]).to eq(0)
    end

    it "computes the total and a nil delta when last month is zero" do
      # 注文総数と前月比もサーバーで算出する（フロントでは計算しない）
      expect(stats[:total_orders]).to eq(3)
      expect(stats[:orders_delta_percent]).to be_nil
    end
  end

  it "stats computes orders_delta_percent against last month" do
    old = create_order_with_line(order_number: "ORD-DS-OLD", product: products(:one), quantity: 1)
    old.update_column(:created_at, 1.month.ago)

    stats = @dashboard.stats
    expect(stats[:orders_this_month]).to eq(3)
    expect(stats[:orders_last_month]).to eq(1)
    expect(stats[:orders_delta_percent]).to eq(200) # (3 - 1) / 1 * 100
    expect(stats[:total_orders]).to eq(4)
  end

  it "stats products and stock_quantity track newly created records" do
    # 既存の棚を使う（新規の棚・倉庫を作ると、商品数と倉庫数が一緒に増えて
    # 「商品マスターを数えているか」の区別がつかなくなるため）
    create_stocked_product(code: "DS-NEW", quantity: 7, shelf: shelves(:a001_001))

    stats = @dashboard.stats
    expect(stats[:products]).to eq(3) # フィクスチャ2件＋作成した1件
    expect(stats[:stock_quantity]).to eq(42) # フィクスチャ35＋作成した7
  end

  it "daily_orders covers 14 days ending today" do
    # フィクスチャの created_at は投入時刻（実日付）になるため、
    # 固定した「今日」の範囲に入るよう明示する
    Order.update_all(created_at: Time.zone.local(2026, 12, 12, 9, 0, 0))
    travel_to Time.zone.local(2026, 12, 12, 12, 0, 0) do
      daily = @dashboard.daily_orders
      expect(daily.size).to eq(14)
      expect(daily.last[:date]).to eq(Time.zone.today.strftime("%m/%d"))
      expect(daily.all? { |d| d[:orders].is_a?(Integer) && d[:orders] >= 0 }).to be_truthy
      # フィクスチャの注文3件はすべて14日以内（当日）に作られているので、
      # 日別件数の合計は3になる（集計対象を絞る実装に化けたら検出できる）
      expect(daily.sum { |d| d[:orders] }).to eq(3)
    end
  end

  it "daily_orders buckets by Japan-time date, not UTC date" do
    # 深夜0時30分（JST）に登録された注文は、UTC では前日15時30分。
    # 日別集計は業務タイムゾーン（Asia/Tokyo）の日付で数える
    Order.update_all(created_at: Time.zone.local(2026, 12, 10, 12, 0, 0))
    early = create_order_with_line(order_number: "ORD-DS-EARLY", product: products(:one), quantity: 1)
    early.update_column(:created_at, Time.zone.local(2026, 12, 12, 0, 30, 0))

    travel_to Time.zone.local(2026, 12, 12, 12, 0, 0) do
      daily = @dashboard.daily_orders.index_by { |d| d[:date] }
      expect(daily["12/12"][:orders]).to eq(1)
      expect(daily["12/11"][:orders]).to eq(0)
      expect(daily["12/10"][:orders]).to eq(3)
    end
  end

  context "status_breakdown with only fixtures" do
    let(:by_name) { @dashboard.status_breakdown.index_by { |item| item[:name] } }

    it "has one entry per status" do
      # 未出荷・引当済・箱割り済・一部出荷済み・出荷済・発券済・一部返品・全返品・キャンセル
      expect(@dashboard.status_breakdown.size).to eq(Order::STATUSES.size)
    end

    it "counts the statuses present in fixtures" do
      expect(by_name["未出荷"][:value]).to eq(1)
      expect(by_name["出荷済"][:value]).to eq(1)
      expect(by_name["キャンセル"][:value]).to eq(1)
    end

    it "reports zero for the other statuses" do
      expect(by_name["引当済"][:value]).to eq(0)
      expect(by_name["箱割り済"][:value]).to eq(0)
      expect(by_name["一部出荷済み"][:value]).to eq(0)
      expect(by_name["一部返品"][:value]).to eq(0)
      expect(by_name["全返品"][:value]).to eq(0)
    end
  end

  it "monthly_orders covers 6 months" do
    # フィクスチャの配送予定日は 2026年12月 で固定されているため、
    # 実行日が離れると「2026/12」が直近6か月の枠から外れてしまう。
    # 末月の決定に使う今日の日付を固定し、実行日に依存しないようにする。
    travel_to Time.zone.local(2026, 12, 15, 12, 0, 0) do
      monthly = @dashboard.monthly_orders
      expect(monthly.size).to eq(6)
      december = monthly.find { |m| m[:month] == "2026/12" }
      expect(december[:orders]).to eq(3)
    end
  end

  it "recent_orders returns fixture orders with product labels" do
    recent = @dashboard.recent_orders
    expect(recent.size).to eq(3)
    expect(recent.map { |o| o[:order_number] }.sort).to eq(%w[ORD-2026-001 ORD-2026-002 ORD-2026-003])
    # present? だけでは中身の取り違えを検出できないため、具体値まで見る
    first = recent.find { |o| o[:order_number] == "ORD-2026-001" }
    expect(first[:product_label]).to eq("SKU-001 商品A")
    expect(first[:status_label]).to eq("未出荷")
    shipped = recent.find { |o| o[:order_number] == "ORD-2026-002" }
    expect(shipped[:status_label]).to eq("出荷済")
  end

  it "low_stock_alerts is empty when no product has a threshold" do
    expect(@dashboard.low_stock_alerts).to eq([])
  end

  it "low_stock_alerts returns alerting products with unallocated quantity and threshold" do
    create_stocked_product(code: "DS-LOW", quantity: 2, low_stock_threshold: 5)
    create_stocked_product(code: "DS-OK", quantity: 9, low_stock_threshold: 5)

    alerts = @dashboard.low_stock_alerts
    expect(alerts.size).to eq(1)
    expect(alerts.first[:product_label]).to eq("DS-LOW 商品DS-LOW")
    expect(alerts.first[:unallocated_quantity]).to eq(2)
    expect(alerts.first[:low_stock_threshold]).to eq(5)
  end

  context "expiry_alerts with lots near and past expiry" do
    around do |example|
      travel_to(Time.zone.local(2026, 12, 12, 12, 0, 0)) { example.run }
    end

    before do
      @near = Stock.create!(product_variant: product_variants(:one), shelf: shelves(:a001_001), quantity: 6,
                            allocated_quantity: 2, expiry_date: Date.new(2026, 12, 19))
      @expired = Stock.create!(product_variant: product_variants(:two), shelf: shelves(:a002_001), quantity: 4,
                               expiry_date: Date.new(2026, 12, 10))
      Stock.create!(product_variant: product_variants(:one), shelf: shelves(:a001_002), quantity: 9,
                    expiry_date: Date.new(2026, 12, 20))
      @alerts = @dashboard.expiry_alerts
    end

    it "lists lots expiring within 7 days and expired lots, earliest first" do
      # 8日後（2026-12-20）のロットと期限なしのフィクスチャは含めない
      expect(@alerts.map { |a| a[:id] }).to eq([ @expired.id, @near.id ])
    end

    it "describes the expired lot with its location" do
      first = @alerts.first
      expect(first[:product_label]).to eq("SKU-002 商品B")
      expect(first[:warehouse_label]).to eq("MAIN メイン倉庫")
      expect(first[:location_label]).to eq("A002 第2倉庫")
      expect(first[:shelf_code]).to eq("001")
      expect(first[:lot_number]).to eq(@expired.lot_number)
    end

    it "reports days and quantities of the expired lot" do
      first = @alerts.first
      expect(first[:expiry_date]).to eq("2026-12-10")
      expect(first[:days_until_expiry]).to eq(-2)
      expect(first[:quantity]).to eq(4)
      expect(first[:expired_quantity]).to eq(4)
    end

    it "reports days and quantities of the lot expiring in 7 days" do
      last = @alerts.last
      expect(last[:days_until_expiry]).to eq(7)
      expect(last[:quantity]).to eq(6)
      expect(last[:allocated_quantity]).to eq(2)
      expect(last[:expired_quantity]).to eq(0)
    end

    it "reports the total and no hidden alerts when within the display limit" do
      expect(@dashboard.expiry_alerts_total).to eq(2)
      expect(@dashboard.expiry_alerts_hidden_count).to eq(0)
    end
  end

  context "expiry_alerts beyond the display limit" do
    around do |example|
      travel_to(Time.zone.local(2026, 12, 12, 12, 0, 0)) { example.run }
    end

    before do
      # 上限（20件）を超える25ロット。期限は作成順に遅くし、
      # 表示に残るのが期限の早い20件であることを確認できるようにする
      @stocks = (0...25).map do |i|
        shelf = Shelf.create!(location: locations(:a001), code: format("E%03d", i), name: "期限棚")
        Stock.create!(product_variant: product_variants(:one), shelf: shelf, quantity: 1,
                      expiry_date: Date.new(2026, 12, 12) - (24 - i))
      end
    end

    it "caps the list at the limit, keeping the earliest expiry first" do
      alerts = @dashboard.expiry_alerts

      expect(alerts.size).to eq(Reports::DashboardStats::EXPIRY_ALERT_LIMIT)
      expect(alerts.map { |a| a[:id] }).to eq(@stocks.first(20).map(&:id))
    end

    it "reports the total and hidden counts beyond the limit" do
      expect(@dashboard.expiry_alerts_total).to eq(25)
      expect(@dashboard.expiry_alerts_hidden_count).to eq(5)

      snapshot = @dashboard.snapshot
      expect(snapshot[:expiry_alerts].size).to eq(20)
      expect(snapshot[:expiry_alerts_total]).to eq(25)
      expect(snapshot[:expiry_alerts_hidden_count]).to eq(5)
    end
  end

  it "expiry_alerts is empty when no lot is near expiry" do
    expect(@dashboard.expiry_alerts).to eq([])
  end

  it "overdue_orders lists unshipped orders past delivery date with days overdue" do
    travel_to Time.zone.local(2026, 12, 5, 12, 0, 0) do
      allocated = create_order_with_line(order_number: "ORD-DS-LATE", product: products(:one),
                                         quantity: 1, delivery_date: Date.new(2026, 12, 4))
      allocated.update_column(:status, "allocated")
      create_order_with_line(order_number: "ORD-DS-TODAY", product: products(:one),
                             quantity: 1, delivery_date: Date.new(2026, 12, 5))
      shipped = create_order_with_line(order_number: "ORD-DS-SHIPPED", product: products(:one),
                                       quantity: 1, delivery_date: Date.new(2026, 12, 1))
      shipped.update_column(:status, "shipped")
      cancelled = create_order_with_line(order_number: "ORD-DS-CANCELLED", product: products(:one),
                                         quantity: 1, delivery_date: Date.new(2026, 12, 1))
      cancelled.update_column(:status, "cancelled")

      overdue = @dashboard.overdue_orders
      # フィクスチャの ORD-2026-001（2026-12-01・未出荷）と引当済の1件だけが対象。
      # 当日期限・出荷済・キャンセルは含めない。遅延の大きい順に並ぶ
      expect(overdue.map { |o| o[:order_number] }).to eq(%w[ORD-2026-001 ORD-DS-LATE])
      expect(overdue.first[:delivery_date]).to eq("2026-12-01")
      expect(overdue.first[:days_overdue]).to eq(4)
      expect(overdue.first[:status_label]).to eq("未出荷")
      expect(overdue.last[:days_overdue]).to eq(1)
      expect(overdue.last[:status_label]).to eq("引当済")
    end
  end

  it "overdue_inbound_schedules lists pending schedules past scheduled date with days overdue" do
    travel_to Time.zone.local(2026, 12, 5, 12, 0, 0) do
      build_inbound_schedule(number: "INB-DS-LATE", scheduled_date: Date.new(2026, 12, 2))
      build_inbound_schedule(number: "INB-DS-TODAY", scheduled_date: Date.new(2026, 12, 5))
      received = build_inbound_schedule(number: "INB-DS-RECEIVED", scheduled_date: Date.new(2026, 12, 1))
      received.update_column(:status, "received")

      overdue = @dashboard.overdue_inbound_schedules
      # フィクスチャの入庫予定はどちらも 2026-12-05 時点では遅延していない
      expect(overdue.map { |s| s[:schedule_number] }).to eq(%w[INB-DS-LATE])
      expect(overdue.first[:scheduled_date]).to eq("2026-12-02")
      expect(overdue.first[:days_overdue]).to eq(3)
    end
  end

  context "alert lists beyond the display limit" do
    it "caps low_stock_alerts at the limit, keeping product code order, with total and hidden counts" do
      # 在庫なし＋下限1の商品は全て在庫アラート対象になる
      (0...25).each do |i|
        create_product(code: format("DS-L%02d", i), name: "低在庫#{i}", category: "テスト",
                        weight_grams: 100, packing_type: "small", low_stock_threshold: 1)
      end

      alerts = @dashboard.low_stock_alerts
      expect(alerts.size).to eq(Reports::DashboardStats::LOW_STOCK_ALERT_LIMIT)
      expect(alerts.map { |a| a[:product_label] })
        .to eq((0...20).map { |i| format("DS-L%02d 低在庫%d", i, i) })
      expect(@dashboard.low_stock_alerts_total).to eq(25)
      expect(@dashboard.low_stock_alerts_hidden_count).to eq(5)

      snapshot = @dashboard.snapshot
      expect(snapshot[:low_stock_alerts].size).to eq(20)
      expect(snapshot[:low_stock_alerts_total]).to eq(25)
      expect(snapshot[:low_stock_alerts_hidden_count]).to eq(5)
    end

    it "caps overdue_orders at the limit, most overdue first, with total and hidden counts" do
      travel_to Time.zone.local(2026, 12, 5, 12, 0, 0) do
        # フィクスチャの ORD-2026-001（2026-12-01・未出荷）＋24件で計25件
        (0...24).each do |i|
          create_order_with_line(order_number: format("ORD-DS-LATE-%02d", i),
                                 product: products(:one), quantity: 1,
                                 delivery_date: Date.new(2026, 12, 4))
        end

        overdue = @dashboard.overdue_orders
        expect(overdue.size).to eq(Reports::DashboardStats::OVERDUE_ORDER_LIMIT)
        expect(overdue.first[:order_number]).to eq("ORD-2026-001")
        expect(overdue.last[:order_number]).to eq("ORD-DS-LATE-18")
        expect(@dashboard.overdue_orders_total).to eq(25)
        expect(@dashboard.overdue_orders_hidden_count).to eq(5)

        snapshot = @dashboard.snapshot
        expect(snapshot[:overdue_orders].size).to eq(20)
        expect(snapshot[:overdue_orders_total]).to eq(25)
        expect(snapshot[:overdue_orders_hidden_count]).to eq(5)
      end
    end

    it "caps overdue_inbound_schedules at the limit, oldest first, with total and hidden counts" do
      travel_to Time.zone.local(2026, 12, 5, 12, 0, 0) do
        (0...25).each do |i|
          build_inbound_schedule(number: format("INB-DS-%02d", i),
                                 scheduled_date: Date.new(2026, 12, 4))
        end

        overdue = @dashboard.overdue_inbound_schedules
        expect(overdue.size).to eq(Reports::DashboardStats::OVERDUE_INBOUND_LIMIT)
        expect(overdue.map { |s| s[:schedule_number] })
          .to eq((0...20).map { |i| format("INB-DS-%02d", i) })
        expect(@dashboard.overdue_inbound_schedules_total).to eq(25)
        expect(@dashboard.overdue_inbound_schedules_hidden_count).to eq(5)

        snapshot = @dashboard.snapshot
        expect(snapshot[:overdue_inbound_schedules].size).to eq(20)
        expect(snapshot[:overdue_inbound_schedules_total]).to eq(25)
        expect(snapshot[:overdue_inbound_schedules_hidden_count]).to eq(5)
      end
    end

    it "reports zero hidden counts when within the display limit" do
      travel_to Time.zone.local(2026, 12, 5, 12, 0, 0) do
        expect(@dashboard.low_stock_alerts_total).to eq(0)
        expect(@dashboard.low_stock_alerts_hidden_count).to eq(0)
        expect(@dashboard.overdue_orders_total).to eq(1)
        expect(@dashboard.overdue_orders_hidden_count).to eq(0)
        expect(@dashboard.overdue_inbound_schedules_total).to eq(0)
        expect(@dashboard.overdue_inbound_schedules_hidden_count).to eq(0)
      end
    end
  end

  private

  def build_inbound_schedule(number:, scheduled_date:)
    schedule = InboundSchedule.new(
      schedule_number: number, supplier: suppliers(:sup_one),
      warehouse: warehouses(:main), scheduled_date: scheduled_date, status: "pending"
    )
    schedule.inbound_schedule_lines.build(product_variant: product_variants(:one), quantity: 1)
    schedule.save!
    schedule
  end
end
