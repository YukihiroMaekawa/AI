# frozen_string_literal: true

# ダッシュボード（トップ画面）用の集計クエリオブジェクト。
# 統計値・日別/月別の注文件数・ステータス内訳・直近の注文をまとめて返す。
class Reports::DashboardStats
  # キャッシュキーの算出元テーブル。いずれかの作成・更新・削除で
  # 件数か最大 updated_at が動くため、キーが変わって再計算される。
  # 集計値そのものだけでなく、表示ラベルの出どころも含める
  # （期限接近アラートの倉庫・ロケーション・棚、直近の注文の顧客）。
  # 含めないと改名してもキーが変わらず、古い名前が残り続ける
  CACHE_SOURCE_MODELS = [
    Order, OrderLine, Product, ProductVariant, ProductRegistry,
    ProductVariantStock, Stock, InboundSchedule,
    Warehouse, Location, Shelf, Customer
  ].freeze
  # snapshot の形を変えたらバージョンを上げる（古い形のキャッシュを画面へ渡さない）
  CACHE_KEY_PREFIX = "dashboard_stats/v3"

  # アラート一覧の表示上限。対象が大量にあっても props と画面が
  # 際限なく大きくならないよう、総件数・隠れた件数と併せて返す
  EXPIRY_ALERT_LIMIT = 20
  LOW_STOCK_ALERT_LIMIT = 20
  OVERDUE_ORDER_LIMIT = 20
  OVERDUE_INBOUND_LIMIT = 20

  # ダッシュボード画面の props 一式（HomeController がそのまま渡す形）
  def snapshot
    {
      stats: stats,
      daily_orders: daily_orders,
      status_breakdown: status_breakdown,
      monthly_orders: monthly_orders,
      recent_orders: recent_orders,
      low_stock_alerts: low_stock_alerts,
      low_stock_alerts_total: low_stock_alerts_total,
      low_stock_alerts_hidden_count: low_stock_alerts_hidden_count,
      expiry_alerts: expiry_alerts,
      expiry_alerts_total: expiry_alerts_total,
      expiry_alerts_hidden_count: expiry_alerts_hidden_count,
      overdue_orders: overdue_orders,
      overdue_orders_total: overdue_orders_total,
      overdue_orders_hidden_count: overdue_orders_hidden_count,
      overdue_inbound_schedules: overdue_inbound_schedules,
      overdue_inbound_schedules_total: overdue_inbound_schedules_total,
      overdue_inbound_schedules_hidden_count: overdue_inbound_schedules_hidden_count
    }
  end

  # props 一式をキャッシュ経由で返す。キーは算出元テーブルの状態と当日から
  # 組み立てる（バージョン方式）ため、関連データの変更でも、日付の切り替わり
  # （遅延・期限接近アラートはデータ変更がなくても日付で変化する）でも古い結果が
  # 残らない。キャッシュストア障害時は fetch が素通りして通常集計になる
  def self.cached_snapshot
    Rails.cache.fetch(cache_key) { new.snapshot }
  end

  def self.cache_key
    versions = CACHE_SOURCE_MODELS.map do |model|
      count, max_updated_at = model.pick(Arel.sql("COUNT(*)"), Arel.sql("MAX(updated_at)"))
      timestamp = max_updated_at ? "#{max_updated_at.to_i}.#{max_updated_at.usec}" : "-"
      "#{model.table_name}=#{count}:#{timestamp}"
    end
    "#{CACHE_KEY_PREFIX}/#{Date.current.iso8601}/#{versions.join("/")}"
  end

  def stats
    this_month = orders_in_month(Time.zone.today.beginning_of_month).count
    last_month = orders_in_month(1.month.ago.beginning_of_month).count
    {
      products: Product.count,
      stock_quantity: ProductVariantStock.sum(:quantity),
      pending_orders: Order.pending.count,
      allocated_orders: Order.allocated.count,
      shipped_orders: Order.shipped.count,
      orders_this_month: this_month,
      orders_last_month: last_month,
      # 前月比（%）と注文総数もここで算出して渡し、フロントは表示だけに徹する
      orders_delta_percent: last_month.positive? ? ((this_month - last_month).to_f / last_month * 100).round : nil,
      total_orders: Order.count
    }
  end

  # 直近14日間の日別注文件数（登録日ベース、0件の日も埋める）。
  # created_at は UTC 保存のため、業務タイムゾーンの日付に直して集計する
  # （DATE(created_at) のままだと DB セッションのタイムゾーンで日が切れる）
  def daily_orders
    counts = Order.where(created_at: 13.days.ago.beginning_of_day..)
                  .group(Arel.sql("(created_at AT TIME ZONE 'UTC' AT TIME ZONE '#{Time.zone.tzinfo.identifier}')::date")).count
    (0..13).map do |i|
      date = (13 - i).days.ago.to_date
      { date: date.strftime("%m/%d"), orders: counts[date] || 0 }
    end
  end

  # 注文ステータスの内訳（ドーナツグラフ用）。
  # 色は持たず、フロント側のステータス色マップ（statusChartColors）が決める
  def status_breakdown
    counts = Order.group(:status).count
    Order::STATUSES.map do |status, label|
      { status: status, name: label, value: counts[status] || 0 }
    end
  end

  # 月別注文件数（配送予定日ベース）。最新の配送予定月を末月とする直近6か月
  # （将来の配送予定がある場合もグラフから漏れないように）
  def monthly_orders
    latest = [ Time.zone.today, Order.maximum(:delivery_date) ].compact.max
    first_month = latest.beginning_of_month << 5
    counts = Order.where(delivery_date: first_month..)
                  .group("DATE_TRUNC('month', delivery_date)").count
    (0..5).map do |i|
      month = (first_month >> i)
      key = counts.keys.find { |k| k.to_date == month }
      { month: month.strftime("%Y/%m"), orders: key ? counts[key] : 0 }
    end
  end

  # 在庫アラート対象のSKU（下限数を設定したSKUのうち、全倉庫合計の
  # 未引当数が下限を下回るもの）。判定は Inventory::LowStockAlerts が持ち、
  # ここでは表示用の形に整えるだけ。表示はSKU順に
  # LOW_STOCK_ALERT_LIMIT 件までで、超過分は total / hidden_count で知らせる
  def low_stock_alerts
    Inventory::LowStockAlerts.all(limit: LOW_STOCK_ALERT_LIMIT).map do |alert|
      variant = alert[:product_variant]
      {
        product_variant_id: variant.id,
        product_label: variant.sku_label,
        unallocated_quantity: alert[:unallocated_quantity],
        low_stock_threshold: variant.product_registry.low_stock_threshold
      }
    end
  end

  # 在庫アラートの対象総件数（表示上限で切り捨てる前の件数）
  def low_stock_alerts_total
    @low_stock_alerts_total ||= Inventory::LowStockAlerts.count
  end

  # 表示上限を超えて隠れている在庫アラートの件数（0 なら全件表示）
  def low_stock_alerts_hidden_count
    hidden_count(low_stock_alerts_total, LOW_STOCK_ALERT_LIMIT)
  end

  # 期限接近アラート対象のロット（賞味期限が Stock::EXPIRY_ALERT_DAYS 日以内、
  # 期限切れ済みも含む）。判定は Stock.expiry_alerts が持ち、
  # ここでは表示用の形に整えるだけ。数量は在庫数そのもので、
  # 引当済み数・期限切れ数は内訳として併せて渡す。
  # 表示は期限の早い順に EXPIRY_ALERT_LIMIT 件までで、超過分は
  # expiry_alerts_total / expiry_alerts_hidden_count で知らせる
  def expiry_alerts
    Stock.expiry_alerts.limit(EXPIRY_ALERT_LIMIT).map do |stock|
      warehouse = stock.shelf.location.warehouse
      {
        id: stock.id,
        product_label: stock.product_variant.sku_label,
        warehouse_label: warehouse.label,
        location_label: stock.shelf.location.label,
        shelf_code: stock.shelf.code,
        lot_number: stock.lot_number,
        expiry_date: stock.expiry_date.iso8601,
        days_until_expiry: stock.days_until_expiry,
        quantity: stock.quantity,
        allocated_quantity: stock.allocated_quantity,
        expired_quantity: stock.expired_quantity
      }
    end
  end

  # 期限接近アラートの対象総件数（表示上限で切り捨てる前の件数）。
  # 件数バッジはこちらを表示し、上限で隠れた分を過少に見せない
  def expiry_alerts_total
    @expiry_alerts_total ||= Stock.expiry_alerts.count
  end

  # 表示上限を超えて隠れている期限接近アラートの件数（0 なら全件表示）
  def expiry_alerts_hidden_count
    hidden_count(expiry_alerts_total, EXPIRY_ALERT_LIMIT)
  end

  # 遅延アラート対象の注文（配送予定日を過ぎても未出荷のもの）。
  # 判定は Order.overdue が持ち、ここでは表示用の形に整えるだけ。
  # 表示は遅延の大きい順に OVERDUE_ORDER_LIMIT 件までで、
  # 超過分は total / hidden_count で知らせる
  def overdue_orders
    Order.overdue.limit(OVERDUE_ORDER_LIMIT).map do |order|
      {
        id: order.id,
        order_number: order.order_number,
        delivery_date: order.delivery_date.iso8601,
        days_overdue: order.days_overdue,
        status: order.status,
        status_label: order.status_label
      }
    end
  end

  # 遅延注文の対象総件数（表示上限で切り捨てる前の件数）
  def overdue_orders_total
    @overdue_orders_total ||= Order.overdue.count
  end

  # 表示上限を超えて隠れている遅延注文の件数（0 なら全件表示）
  def overdue_orders_hidden_count
    hidden_count(overdue_orders_total, OVERDUE_ORDER_LIMIT)
  end

  # 遅延アラート対象の入庫予定（入庫予定日を過ぎても未入庫のもの）。
  # 判定は InboundSchedule.overdue が持ち、ここでは表示用の形に整えるだけ。
  # 表示は入庫予定日の古い順に OVERDUE_INBOUND_LIMIT 件までで、
  # 超過分は total / hidden_count で知らせる
  def overdue_inbound_schedules
    InboundSchedule.overdue.limit(OVERDUE_INBOUND_LIMIT).map do |schedule|
      {
        id: schedule.id,
        schedule_number: schedule.schedule_number,
        scheduled_date: schedule.scheduled_date.iso8601,
        days_overdue: schedule.days_overdue
      }
    end
  end

  # 遅延入庫予定の対象総件数（表示上限で切り捨てる前の件数）
  def overdue_inbound_schedules_total
    @overdue_inbound_schedules_total ||= InboundSchedule.overdue.count
  end

  # 表示上限を超えて隠れている遅延入庫予定の件数（0 なら全件表示）
  def overdue_inbound_schedules_hidden_count
    hidden_count(overdue_inbound_schedules_total, OVERDUE_INBOUND_LIMIT)
  end

  # 直近の注文5件（表示項目は OrderSerializer の共通形から抜き出す）
  def recent_orders
    Order.includes(:customer, order_lines: { product_variant: :product }).order(created_at: :desc).limit(5).map do |order|
      OrderSerializer.new(order).base.slice(
        :id, :order_number, :product_label, :quantity, :recipient_name,
        :delivery_date, :status, :status_label
      )
    end
  end

  private

  # 表示上限を超えて隠れている件数（総件数が上限以下なら0）
  def hidden_count(total, limit)
    [ total - limit, 0 ].max
  end

  def orders_in_month(month_start)
    Order.where(created_at: month_start...month_start.next_month)
  end
end
