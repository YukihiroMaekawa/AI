# frozen_string_literal: true

# 出庫登録は箱（伝票）単位で行う
class ShipmentsController < ApplicationController
  def index
    waiting = ShipmentBox.where(status: "packed").ordered
              .includes(:order, items: { allocation: :stock })
              .order("orders.delivery_date", :id)
              .joins(:order).map { |box| summary(box) }
    shipped = ShipmentBox.where(status: "shipped")
              .includes(:order, items: { allocation: :stock })
              .order(shipped_at: :desc).limit(20).map { |box| summary(box) }
    render inertia: "shipments/index", props: { waiting: waiting, shipped: shipped }
  end

  def show
    box = ShipmentBox.find(params[:id])
    if box.shipped?
      return redirect_to shipments_path, inertia: { errors: { base: "この箱は出庫済みです" } }
    end

    render inertia: "orders/shipment", props: { shipment: detail(box) }
  end

  def create
    box = ShipmentBox.find(params[:id])
    BoxShipper.new(box).ship!
    redirect_to shipments_path
  rescue BoxShipper::Error => e
    redirect_to shipment_shipment_box_path(box), inertia: { errors: { base: e.message } }
  end

  private

  def summary(box)
    order = box.order
    allocations = box.allocations
    total = allocations.size
    inspected = allocations.count { |a| a.inspected_at.present? }
    {
      id: box.id,
      order_id: order.id,
      order_number: order.order_number,
      slip_number: box.slip_number,
      delivery_type_label: box.delivery_type_label,
      recipient_name: order.recipient_name,
      delivery_date: order.delivery_date&.to_s,
      carrier_label: order.carrier_label,
      total_quantity: box.items.sum(&:quantity),
      inspected_count: inspected,
      total_count: total,
      ready: total.positive? && inspected == total
    }
  end

  def detail(box)
    lines = box.items.includes(allocation: { stock: [ :product, { shelf: :location } ] }).map { |item|
              alloc = item.allocation
              serializer = AllocationSerializer.new(alloc)
              serializer.base.merge(
                quantity: item.quantity,
                product_label: serializer.product_label,
                stock_before: alloc.stock.quantity,
                stock_after: alloc.stock.quantity - item.quantity,
                inspected: serializer.inspected
              )
            }
    summary(box).merge(lines: lines)
  end
end
