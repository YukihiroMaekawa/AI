# frozen_string_literal: true

require "rails_helper"

RSpec.describe DashboardStats do
  before do
    @dashboard = DashboardStats.new
  end

  it "stats counts fixtures" do
    stats = @dashboard.stats
    # 期待値は検証対象と同じクエリで組み立てず、フィクスチャの具体値で固定する
    # （Product.count 同士の比較では、別モデルを数える実装に化けても
    #  フィクスチャ件数が同数だと検出できないため）
    expect(stats[:products]).to eq(2)
    expect(stats[:pending_orders]).to eq(1)
    expect(stats[:shipped_orders]).to eq(1)
    expect(stats[:allocated_orders]).to eq(0)
    expect(stats[:stock_quantity]).to eq(35)
    # フィクスチャの注文はすべて当月の作成になる
    expect(stats[:orders_this_month]).to eq(3)
    expect(stats[:orders_last_month]).to eq(0)
    # 注文総数と前月比もサーバーで算出する（フロントでは計算しない）。
    # 先月が0件のとき前月比は nil
    expect(stats[:total_orders]).to eq(3)
    expect(stats[:orders_delta_percent]).to be_nil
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
    daily = @dashboard.daily_orders
    expect(daily.size).to eq(14)
    expect(daily.last[:date]).to eq(Time.zone.today.strftime("%m/%d"))
    expect(daily.all? { |d| d[:orders].is_a?(Integer) && d[:orders] >= 0 }).to be_truthy
    # フィクスチャの注文3件はすべて14日以内（当日）に作られているので、
    # 日別件数の合計は3になる（集計対象を絞る実装に化けたら検出できる）
    expect(daily.sum { |d| d[:orders] }).to eq(3)
  end

  it "status_breakdown has one entry per status with fixture counts" do
    breakdown = @dashboard.status_breakdown
    expect(breakdown.size).to eq(Order::STATUSES.size)
    by_name = breakdown.index_by { |item| item[:name] }
    expect(by_name["未出荷"][:value]).to eq(1)
    expect(by_name["出荷済"][:value]).to eq(1)
    expect(by_name["キャンセル"][:value]).to eq(1)
    expect(by_name["引当済"][:value]).to eq(0)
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

  it "low_stock_alerts returns alerting products with available quantity and threshold" do
    create_stocked_product(code: "DS-LOW", quantity: 2, low_stock_threshold: 5)
    create_stocked_product(code: "DS-OK", quantity: 9, low_stock_threshold: 5)

    alerts = @dashboard.low_stock_alerts
    expect(alerts.size).to eq(1)
    expect(alerts.first[:product_label]).to eq("DS-LOW 商品DS-LOW")
    expect(alerts.first[:available_quantity]).to eq(2)
    expect(alerts.first[:low_stock_threshold]).to eq(5)
  end
end
