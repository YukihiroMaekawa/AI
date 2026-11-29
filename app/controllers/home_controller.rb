# frozen_string_literal: true

class HomeController < InertiaController
  def index
    render inertia: "home/index", props: {
      stats: {
        products: Product.count,
        stock_quantity: Stock.sum(:quantity),
        pending_orders: Order.in_status("pending").count,
        allocated_orders: Order.in_status("allocated").count,
        shipped_orders: Order.in_status("shipped").count,
        orders_this_month: orders_in_month(Time.zone.today.beginning_of_month).count,
        orders_last_month: orders_in_month(1.month.ago.beginning_of_month).count
      },
      daily_orders: daily_orders,
      status_breakdown: status_breakdown,
      monthly_orders: monthly_orders,
      recent_orders: recent_orders
    }
  end

  private

  def orders_in_month(month_start)
    Order.where(created_at: month_start...month_start.next_month)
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
    colors = { "pending" => "yellow.6", "allocated" => "blue.6",
               "shipped" => "teal.6", "cancelled" => "gray.5" }
    Order::STATUSES.map do |status, label|
      { name: label, value: Order.in_status(status).count, color: colors[status] }
    end
  end

  # 直近6か月の月別注文件数（配送予定日ベース）
  def monthly_orders
    first_month = 5.months.ago.beginning_of_month.to_date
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
    Order.includes(:product).order(created_at: :desc).limit(5).map do |order|
      {
        id: order.id,
        order_number: order.order_number,
        product_label: order.product.label,
        quantity: order.quantity,
        recipient_name: order.recipient_name,
        delivery_date: order.delivery_date&.iso8601,
        status: order.status,
        status_label: order.status_label
      }
    end
  end
end
