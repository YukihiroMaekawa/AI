# frozen_string_literal: true

class HomeController < InertiaController
  def index
    render inertia: "home/index", props: {
      stats: {
        products: Product.count,
        stock_quantity: Stock.sum(:quantity),
        pending_orders: Order.where(status: "pending").count,
        allocated_orders: Order.where(status: "allocated").count,
        shipped_orders: Order.where(status: "shipped").count
      }
    }
  end
end
