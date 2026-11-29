# frozen_string_literal: true

class HomeController < InertiaController
  def index
    render inertia: "home/index", props: {
      stats: {
        products: Product.count,
        stock_quantity: Stock.sum(:quantity),
        pending_orders: Order.in_status("pending").count,
        allocated_orders: Order.in_status("allocated").count,
        shipped_orders: Order.in_status("shipped").count
      }
    }
  end
end
