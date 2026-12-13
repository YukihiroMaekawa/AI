# frozen_string_literal: true

require "rails_helper"

# Reports::DashboardStats.cached_snapshot のキャッシュ検証。
# test 環境の Rails.cache は :null_store のため、振る舞いはメモリストアに
# 差し替えて検証する（development / production は Redis ストア）。
RSpec.describe "Reports::DashboardStats cache" do
  before do
    allow(Rails).to receive(:cache).and_return(ActiveSupport::Cache::MemoryStore.new)
  end

  it "serves the second snapshot from cache without rerunning aggregation queries" do
    first = Reports::DashboardStats.cached_snapshot

    queries = count_sql_queries { @second = Reports::DashboardStats.cached_snapshot }

    # 2回目はキー算出のためのバージョン確認クエリ
    # （算出元テーブルごとの COUNT / MAX(updated_at) を1本ずつ）だけで、
    # 集計クエリは再実行されない
    expect(queries).to eq(6) # 算出元6テーブル（注文・注文明細・商品・商品在庫・在庫・入庫予定）
    expect(@second).to eq(first)
  end

  it "reflects a new order after caching" do
    expect(Reports::DashboardStats.cached_snapshot[:stats][:total_orders]).to eq(3)

    create_order_with_line(order_number: "ORD-CACHE-NEW", product: products(:one), quantity: 1)

    expect(Reports::DashboardStats.cached_snapshot[:stats][:total_orders]).to eq(4)
  end

  it "reflects a deleted order after caching" do
    expect(Reports::DashboardStats.cached_snapshot[:stats][:total_orders]).to eq(3)

    orders(:ord_001).destroy!

    expect(Reports::DashboardStats.cached_snapshot[:stats][:total_orders]).to eq(2)
  end

  it "reflects a low stock alert appearing after stock changes" do
    expect(Reports::DashboardStats.cached_snapshot[:low_stock_alerts]).to eq([])

    create_stocked_product(code: "CACHE-LOW", quantity: 2, low_stock_threshold: 5)

    alerts = Reports::DashboardStats.cached_snapshot[:low_stock_alerts]
    expect(alerts.map { |a| a[:product_label] }).to include("CACHE-LOW 商品CACHE-LOW")
  end

  it "reflects an overdue order created after caching" do
    travel_to Time.zone.local(2026, 12, 10, 12, 0, 0) do
      before_numbers = Reports::DashboardStats.cached_snapshot[:overdue_orders].map { |o| o[:order_number] }

      create_order_with_line(order_number: "ORD-CACHE-LATE", product: products(:one),
                             quantity: 1, delivery_date: Date.new(2026, 12, 9))

      after_numbers = Reports::DashboardStats.cached_snapshot[:overdue_orders].map { |o| o[:order_number] }
      expect(after_numbers - before_numbers).to eq(%w[ORD-CACHE-LATE])
    end
  end

  it "reflects an overdue inbound schedule created after caching" do
    travel_to Time.zone.local(2026, 12, 10, 12, 0, 0) do
      before_numbers = Reports::DashboardStats.cached_snapshot[:overdue_inbound_schedules].map { |s| s[:schedule_number] }

      build_inbound_schedule(number: "INB-CACHE-LATE", scheduled_date: Date.new(2026, 12, 9))

      after_numbers = Reports::DashboardStats.cached_snapshot[:overdue_inbound_schedules].map { |s| s[:schedule_number] }
      expect(after_numbers - before_numbers).to eq(%w[INB-CACHE-LATE])
    end
  end

  it "recomputes when the date rolls over so an order becomes overdue" do
    travel_to Time.zone.local(2026, 12, 10, 12, 0, 0) do
      create_order_with_line(order_number: "ORD-CACHE-TODAY", product: products(:one),
                             quantity: 1, delivery_date: Date.new(2026, 12, 10))
      numbers = Reports::DashboardStats.cached_snapshot[:overdue_orders].map { |o| o[:order_number] }
      expect(numbers).not_to include("ORD-CACHE-TODAY")
    end

    # データ変更がなくても、日付が変わればキーが変わって再計算される
    travel_to Time.zone.local(2026, 12, 11, 12, 0, 0) do
      numbers = Reports::DashboardStats.cached_snapshot[:overdue_orders].map { |o| o[:order_number] }
      expect(numbers).to include("ORD-CACHE-TODAY")
    end
  end

  it "reflects an expiry alert appearing after stock changes and date rollover" do
    stock = nil
    travel_to Time.zone.local(2026, 12, 12, 12, 0, 0) do
      expect(Reports::DashboardStats.cached_snapshot[:expiry_alerts]).to eq([])

      # 8日後期限のロットはまだ対象外だが、在庫変更でキャッシュが切り替わる
      stock = Stock.create!(product: products(:one), shelf: shelves(:a001_001), quantity: 3,
                            expiry_date: Date.new(2026, 12, 20))
      expect(Reports::DashboardStats.cached_snapshot[:expiry_alerts]).to eq([])
    end

    # データ変更がなくても、日付が変われば7日前の範囲に入って表示される
    travel_to Time.zone.local(2026, 12, 13, 12, 0, 0) do
      alerts = Reports::DashboardStats.cached_snapshot[:expiry_alerts]
      expect(alerts.map { |a| a[:id] }).to eq([ stock.id ])
      expect(alerts.first[:days_until_expiry]).to eq(7)
    end
  end

  it "falls back to computing when the cache store is unreachable" do
    allow(Rails).to receive(:cache).and_return(BrokenCacheStore.new)

    snapshot = Reports::DashboardStats.cached_snapshot
    expect(snapshot[:stats][:total_orders]).to eq(3)
    expect(snapshot[:low_stock_alerts]).to eq([])
  end

  private

  def build_inbound_schedule(number:, scheduled_date:)
    schedule = InboundSchedule.new(
      schedule_number: number, supplier: suppliers(:sup_one),
      warehouse: warehouses(:main), scheduled_date: scheduled_date, status: "pending"
    )
    schedule.inbound_schedule_lines.build(product: products(:one), quantity: 1)
    schedule.save!
    schedule
  end
end
