# frozen_string_literal: true

class AllocationsController < ApplicationController
  include WarehouseSelection

  before_action :set_order

  def show
    warehouse = selected_warehouse(order: @order)
    if @order.allocated?
      render inertia: "orders/allocation", props: allocated_props
    else
      allocator = Orders::OrderAllocator.new(@order, warehouse: warehouse)
      render inertia: "orders/allocation", props: preview_props(allocator, warehouse)
    end
  end

  def create
    Orders::OrderAllocator::Allocate.new(@order, warehouse: selected_warehouse(order: @order)).call
    redirect_to orders_path
  rescue Orders::OrderAllocator::InsufficientStock, Orders::OrderAllocator::InvalidStatus,
         Orders::OrderAllocator::WarehouseRequired => e
    redirect_to order_allocation_path(@order), inertia: { errors: { base: e.message } }
  end

  def destroy
    Orders::OrderAllocator::Release.new(@order).call
    redirect_to orders_path
  rescue Orders::OrderAllocator::InvalidStatus => e
    redirect_to order_allocation_path(@order), inertia: { errors: { base: e.message } }
  end

  private

  def set_order
    @order = Order.find(params[:order_id])
  end

  # 引当済みのときの表示項目（確定した引当明細）
  def allocated_props
    rows = @order.allocations.ordered.map { |alloc| serialize_allocation(alloc) }
    { order: serialize_order, mode: "allocated", rows: rows }
  end

  # 引当前の表示項目（按分プレビューと倉庫の選択肢）
  def preview_props(allocator, warehouse)
    line_plans = allocator.plans.map do |plan|
      {
        product_label: plan[:line].product_variant.label,
        quantity: plan[:line].quantity,
        rows: plan[:rows].map { |row| serialize_plan_row(row) },
        total_available: plan[:total_available],
        sufficient: plan[:sufficient]
      }
    end
    {
      order: serialize_order,
      mode: "preview",
      line_plans: line_plans,
      sufficient: allocator.sufficient?,
      warehouses: Warehouse.labeled_options,
      warehouse_id: warehouse&.id
    }
  end

  def serialize_order
    OrderSerializer.new(@order).with_lines
  end

  def serialize_plan_row(row)
    stock = row[:stock]
    {
      location_label: stock.shelf.location.label,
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
