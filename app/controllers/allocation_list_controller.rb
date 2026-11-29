# frozen_string_literal: true

# 在庫引当メニューのトップ。未出荷の注文はこの画面から個別・一括で引当でき、
# 引当済みの注文は引き当てたロケーション・棚の一覧と内訳確認ができる。
class AllocationListController < ApplicationController
  def index
    pending = Order.in_status("pending").includes(:product)
              .order(:delivery_date, :id).map { |order| pending_row(order) }
    allocated = Order.in_status("allocated").includes(:product)
                .order(:delivery_date, :id).map { |order| allocated_row(order) }
    render inertia: "allocations/index", props: {
      pending_orders: pending,
      allocated_orders: allocated,
      result: session.delete(:allocation_result)
    }
  end

  # 個別引当（1件だけその場で引当する）
  def allocate
    order = Order.find(params[:id])
    OrderAllocator.new(order).allocate!
    store_result(allocated: [ order.order_number ], failed: [])
  rescue OrderAllocator::InsufficientStock, OrderAllocator::InvalidStatus => e
    store_result(allocated: [], failed: [ { order_number: order&.order_number, reason: e.message } ])
  ensure
    redirect_to allocations_path
  end

  # 一括引当（選択した未出荷の注文をまとめて引当する。在庫不足の注文は失敗として報告）
  def bulk_allocate
    ids = Array(params[:order_ids]).map(&:to_i)
    allocated = []
    failed = []
    Order.where(id: ids).in_status("pending").order(:delivery_date, :id).each do |order|
      begin
        OrderAllocator.new(order).allocate!
        allocated << order.order_number
      rescue OrderAllocator::InsufficientStock, OrderAllocator::InvalidStatus => e
        failed << { order_number: order.order_number, reason: e.message }
      end
    end
    store_result(allocated: allocated, failed: failed)
    redirect_to allocations_path
  end

  private

  def store_result(allocated:, failed:)
    session[:allocation_result] = { allocated: allocated, failed: failed }
  end

  def pending_row(order)
    available = OrderAllocator.new(order).plan.sum { |row| [ row[:available_quantity], 0 ].max }
    {
      id: order.id,
      order_number: order.order_number,
      product_label: order.product.label,
      quantity: order.quantity,
      recipient_name: order.recipient_name,
      delivery_date: order.delivery_date&.iso8601,
      total_available: available,
      sufficient: available >= order.quantity
    }
  end

  def allocated_row(order)
    {
      id: order.id,
      order_number: order.order_number,
      product_label: order.product.label,
      quantity: order.quantity,
      recipient_name: order.recipient_name,
      delivery_date: order.delivery_date&.iso8601,
      slip_number: order.slip_number,
      lines: order.allocations.ordered.map { |alloc|
        serializer = AllocationSerializer.new(alloc)
        {
          location_label: serializer.location_label,
          shelf_label: serializer.shelf_label,
          quantity: alloc.quantity
        }
      }
    }
  end
end
