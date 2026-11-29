# frozen_string_literal: true

class OrdersController < InertiaController
  PER_PAGE = 20

  def index
    orders = filtered_orders.order(:delivery_date, :order_number)
    total_count = orders.count
    page = [ params[:page].to_i, 1 ].max
    total_pages = [ (total_count / PER_PAGE.to_f).ceil, 1 ].max
    page_orders = orders.offset((page - 1) * PER_PAGE).limit(PER_PAGE)

    render inertia: {
      orders: page_orders.map { |order| serialize(order) },
      pagination: { page: page, total_pages: total_pages, total_count: total_count },
      products: Product.order(:code).map { |p| { id: p.id, label: "#{p.code} #{p.name}" } },
      statuses: Order.status_options,
      filters: filter_params
    }
  end

  private

  def filtered_orders
    scope = Order.includes(:product)
    scope = scope.where("order_number ILIKE ?", "%#{params[:order_number]}%") if params[:order_number].present?
    scope = scope.where(product_id: params[:product_id]) if params[:product_id].present?
    scope = scope.where("recipient_name ILIKE ?", "%#{params[:recipient_name]}%") if params[:recipient_name].present?
    scope = scope.where(status: params[:status]) if params[:status].present?
    scope = scope.where(delivery_date: params[:delivery_from]..) if params[:delivery_from].present?
    scope = scope.where(delivery_date: ..params[:delivery_to]) if params[:delivery_to].present?
    scope
  end

  def filter_params
    {
      order_number: params[:order_number] || "",
      product_id: params[:product_id] || "",
      recipient_name: params[:recipient_name] || "",
      status: params[:status] || "",
      delivery_from: params[:delivery_from] || "",
      delivery_to: params[:delivery_to] || ""
    }
  end

  def serialize(order)
    {
      id: order.id,
      order_number: order.order_number,
      product_label: "#{order.product.code} #{order.product.name}",
      quantity: order.quantity,
      recipient_name: order.recipient_name,
      recipient_address: order.recipient_address,
      recipient_phone: order.recipient_phone || "",
      delivery_date: order.delivery_date&.iso8601,
      status: order.status,
      status_label: order.status_label
    }
  end
end
