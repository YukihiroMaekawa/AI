# frozen_string_literal: true

class AllocationsController < ApplicationController
  before_action :set_order

  def show
    allocator = OrderAllocator.new(@order)
    if @order.status == "allocated"
      allocations = @order.allocations.ordered.to_a
      allocated_by_stock = Allocation.quantities_by_stock(allocations.map(&:stock_id))
      rows = allocations.map { |alloc| serialize_allocation(alloc, allocated_by_stock[alloc.stock_id] || 0) }
      render inertia: "orders/allocation", props: { order: serialize_order, mode: "allocated", rows: rows }
    else
      plan = allocator.plan
      render inertia: "orders/allocation", props: {
        order: serialize_order,
        mode: "preview",
        rows: plan.map { |row| serialize_plan_row(row) },
        required: @order.quantity,
        total_available: allocator.total_available,
        sufficient: allocator.sufficient?
      }
    end
  end

  def create
    OrderAllocator.new(@order).allocate!
    redirect_to orders_path
  rescue OrderAllocator::InsufficientStock, OrderAllocator::InvalidStatus => e
    redirect_to order_allocation_path(@order), inertia: { errors: { base: e.message } }
  end

  def destroy
    OrderAllocator.new(@order).release!
    redirect_to orders_path
  rescue OrderAllocator::InvalidStatus => e
    redirect_to order_allocation_path(@order), inertia: { errors: { base: e.message } }
  end

  private

  def set_order
    @order = Order.find(params[:order_id])
  end

  def serialize_order
    {
      id: @order.id,
      order_number: @order.order_number,
      product_label: "#{@order.product.code} #{@order.product.name}",
      quantity: @order.quantity,
      recipient_name: @order.recipient_name,
      delivery_date: @order.delivery_date&.iso8601,
      status: @order.status,
      status_label: @order.status_label
    }
  end

  def serialize_plan_row(row)
    stock = row[:stock]
    {
      location_label: "#{stock.shelf.location.code} #{stock.shelf.location.name}",
      shelf_label: "棚#{stock.shelf.code}",
      stock_quantity: row[:stock_quantity],
      allocated_quantity: row[:allocated_quantity],
      available_quantity: row[:available_quantity],
      take: row[:take]
    }
  end

  def serialize_allocation(alloc, allocated_quantity)
    serializer = AllocationSerializer.new(alloc)
    {
      location_label: serializer.location_label,
      shelf_label: serializer.shelf_label,
      stock_quantity: alloc.stock.quantity,
      allocated_quantity: allocated_quantity,
      available_quantity: alloc.stock.quantity - allocated_quantity,
      take: alloc.quantity
    }
  end
end
