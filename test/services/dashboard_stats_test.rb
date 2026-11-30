# frozen_string_literal: true

require "test_helper"

class DashboardStatsTest < ActiveSupport::TestCase
  setup do
    @dashboard = DashboardStats.new
  end

  test "stats counts fixtures" do
    stats = @dashboard.stats
    # 期待値は検証対象と同じクエリで組み立てず、フィクスチャの具体値で固定する
    # （Product.count 同士の比較では、別モデルを数える実装に化けても
    #  フィクスチャ件数が同数だと検出できないため）
    assert_equal 2, stats[:products]
    assert_equal 1, stats[:pending_orders]
    assert_equal 1, stats[:shipped_orders]
    assert_equal 0, stats[:allocated_orders]
    assert_equal 35, stats[:stock_quantity]
    # フィクスチャの注文はすべて当月の作成になる
    assert_equal 3, stats[:orders_this_month]
    assert_equal 0, stats[:orders_last_month]
  end

  test "stats products and stock_quantity track newly created records" do
    # 既存の棚を使う（新規の棚・倉庫を作ると、商品数と倉庫数が一緒に増えて
    # 「商品マスターを数えているか」の区別がつかなくなるため）
    create_stocked_product(code: "DS-NEW", quantity: 7, shelf: shelves(:a001_001))

    stats = @dashboard.stats
    assert_equal 3, stats[:products] # フィクスチャ2件＋作成した1件
    assert_equal 42, stats[:stock_quantity] # フィクスチャ35＋作成した7
  end

  test "daily_orders covers 14 days ending today" do
    daily = @dashboard.daily_orders
    assert_equal 14, daily.size
    assert_equal Time.zone.today.strftime("%m/%d"), daily.last[:date]
    assert daily.all? { |d| d[:orders].is_a?(Integer) && d[:orders] >= 0 }
    # フィクスチャの注文3件はすべて14日以内（当日）に作られているので、
    # 日別件数の合計は3になる（集計対象を絞る実装に化けたら検出できる）
    assert_equal 3, daily.sum { |d| d[:orders] }
  end

  test "status_breakdown has one entry per status with fixture counts" do
    breakdown = @dashboard.status_breakdown
    assert_equal Order::STATUSES.size, breakdown.size
    by_name = breakdown.index_by { |item| item[:name] }
    assert_equal 1, by_name["未出荷"][:value]
    assert_equal 1, by_name["出荷済"][:value]
    assert_equal 1, by_name["キャンセル"][:value]
    assert_equal 0, by_name["引当済"][:value]
  end

  test "monthly_orders covers 6 months" do
    # フィクスチャの配送予定日は 2026年12月 で固定されているため、
    # 実行日が離れると「2026/12」が直近6か月の枠から外れてしまう。
    # 末月の決定に使う今日の日付を固定し、実行日に依存しないようにする。
    travel_to Time.zone.local(2026, 12, 15, 12, 0, 0) do
      monthly = @dashboard.monthly_orders
      assert_equal 6, monthly.size
      december = monthly.find { |m| m[:month] == "2026/12" }
      assert_equal 3, december[:orders]
    end
  end

  test "recent_orders returns fixture orders with product labels" do
    recent = @dashboard.recent_orders
    assert_equal 3, recent.size
    assert_equal %w[ORD-2026-001 ORD-2026-002 ORD-2026-003],
                 recent.map { |o| o[:order_number] }.sort
    # present? だけでは中身の取り違えを検出できないため、具体値まで見る
    first = recent.find { |o| o[:order_number] == "ORD-2026-001" }
    assert_equal "SKU-001 商品A", first[:product_label]
    assert_equal "未出荷", first[:status_label]
    shipped = recent.find { |o| o[:order_number] == "ORD-2026-002" }
    assert_equal "出荷済", shipped[:status_label]
  end
end
