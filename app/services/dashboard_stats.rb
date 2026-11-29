# frozen_string_literal: true

# ダッシュボード（トップ画面）用の集計クエリオブジェクト。
# 統計値・日別/月別の注文件数・ステータス内訳・直近の注文をまとめて返す。
class DashboardStats
  def stats
    {
      products: Product.count,
      stock_quantity: ProductStock.sum(:quantity),
      pending_orders: Order.pending.count,
      allocated_orders: Order.allocated.count,
      shipped_orders: Order.shipped.count,
      orders_this_month: orders_in_month(Time.zone.today.beginning_of_month).count,
      orders_last_month: orders_in_month(1.month.ago.beginning_of_month).count
    }
  end

  # 直近14日間の日別注文件数（登録日ベース、0件の日も埋める）
  def daily_orders
    counts = Order.where(created_at: 13.days.ago.beginning_of_day..)
                  .group("DATE(created_at)").count
    (0..13).map do |i|
      date = (13 - i).days.ago.to_date
      { date: date.strftime("%m/%d"), orders: counts[date] || 0 }
    end
  end

  # 注文ステータスの内訳（ドーナツグラフ用）
  def status_breakdown
    colors = { "pending" => "yellow.6", "allocated" => "blue.6", "packed" => "violet.6",
               "shipped" => "teal.6", "cancelled" => "gray.5" }
    counts = Order.group(:status).count
    Order::STATUSES.map do |status, label|
      { name: label, value: counts[status] || 0, color: colors[status] }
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

  # 直近の注文5件
  def recent_orders
    Order.includes(order_lines: :product).order(created_at: :desc).limit(5).map do |order|
      {
        id: order.id,
        order_number: order.order_number,
        product_label: order.product_summary_label,
        quantity: order.total_quantity,
        recipient_name: order.recipient_name,
        delivery_date: order.delivery_date&.iso8601,
        status: order.status,
        status_label: order.status_label
      }
    end
  end

  private

  def orders_in_month(month_start)
    Order.where(created_at: month_start...month_start.next_month)
  end
end
