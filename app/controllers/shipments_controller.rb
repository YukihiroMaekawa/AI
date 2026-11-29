# frozen_string_literal: true

class ShipmentsController < ApplicationController
  def index
    waiting = Order.in_status("allocated").includes(order_lines: :product, allocations: [])
              .order(:delivery_date, :id).map { |order| summary(order) }
    shipped = Order.in_status("shipped").includes(order_lines: :product)
              .order(updated_at: :desc).limit(20).map { |order| summary(order) }
    render inertia: "shipments/index", props: { waiting: waiting, shipped: shipped }
  end

  def show
    order = Order.find(params[:id])
    unless order.status == "allocated"
      return redirect_to shipments_path, inertia: { errors: { base: "出庫登録は引当済みの注文のみ可能です" } }
    end

    render inertia: "orders/shipment", props: { shipment: detail(order) }
  end

  def create
    order = Order.find(params[:id])
    OrderShipper.new(order).ship!
    redirect_to shipments_path
  rescue OrderShipper::Error => e
    redirect_to shipment_order_path(order), inertia: { errors: { base: e.message } }
  end

  private

  def summary(order)
    total = order.allocations.size
    inspected = order.allocations.count { |a| a.inspected_at.present? }
    {
      id: order.id,
      order_number: order.order_number,
      slip_number: order.slip_number,
      product_label: order.product_summary_label,
      quantity: order.total_quantity,
      recipient_name: order.recipient_name,
      delivery_date: order.delivery_date&.to_s,
      carrier_label: order.carrier_label,
      inspected_count: inspected,
      total_count: total,
      ready: total.positive? && inspected == total
    }
  end

  def detail(order)
    lines = order.allocations.ordered.map { |alloc|
              serializer = AllocationSerializer.new(alloc)
              serializer.base.merge(
                product_label: serializer.product_label,
                stock_before: alloc.stock.quantity,
                stock_after: alloc.stock.quantity - alloc.quantity,
                inspected: serializer.inspected
              )
            }
    summary(order).merge(lines: lines)
  end
end
