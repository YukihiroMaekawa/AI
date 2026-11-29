# frozen_string_literal: true

class AllocationsController < ApplicationController
  before_action :set_order

  def show
    warehouse = selected_warehouse
    allocator = OrderAllocator.new(@order, warehouse: warehouse)
    if @order.status == "allocated"
      rows = @order.allocations.ordered.map { |alloc| serialize_allocation(alloc) }
      render inertia: "orders/allocation", props: { order: serialize_order, mode: "allocated", rows: rows }
    else
      line_plans = allocator.plans.map do |plan|
        {
          product_label: plan[:line].product.label,
          quantity: plan[:line].quantity,
          rows: plan[:rows].map { |row| serialize_plan_row(row) },
          total_available: plan[:total_available],
          sufficient: plan[:sufficient]
        }
      end
      render inertia: "orders/allocation", props: {
        order: serialize_order,
        mode: "preview",
        line_plans: line_plans,
        sufficient: allocator.sufficient?,
        warehouses: Warehouse.labeled_options,
        warehouse_id: warehouse&.id
      }
    end
  end

  def create
    OrderAllocator.new(@order, warehouse: selected_warehouse).allocate!
    redirect_to orders_path
  rescue OrderAllocator::InsufficientStock, OrderAllocator::InvalidStatus,
         OrderAllocator::WarehouseRequired => e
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

  # 引当倉庫の選択（パラメータ > 注文に設定済み > 先頭の倉庫）
  def selected_warehouse
    Warehouse.find_by(id: params[:warehouse_id]) || @order.warehouse || Warehouse.ordered.first
  end

  def serialize_order
    {
      id: @order.id,
      order_number: @order.order_number,
      warehouse_label: @order.warehouse&.label,
      lines: @order.order_lines.map { |line|
        { product_label: line.product.label, quantity: line.quantity }
      },
      quantity: @order.total_quantity,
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

  def serialize_allocation(alloc)
    serializer = AllocationSerializer.new(alloc)
    {
      product_label: serializer.product_label,
      location_label: serializer.location_label,
      shelf_label: serializer.shelf_label,
      stock_quantity: alloc.stock.quantity,
      allocated_quantity: alloc.stock.allocated_quantity,
      available_quantity: alloc.stock.available_quantity,
      take: alloc.quantity
    }
  end
end
