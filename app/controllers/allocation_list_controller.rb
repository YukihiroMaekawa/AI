# frozen_string_literal: true

# 在庫引当メニューのトップ。未出荷と引当済みの注文を1つの一覧にまとめ、
# 未出荷はこの画面から個別・一括で引当でき、引当済みは引き当てた
# ロケーション・棚を一覧に出す。
class AllocationListController < ApplicationController
  def index
    orders = Order.where(status: %w[pending allocated]).includes(order_lines: :product)
             .order(:delivery_date, :id).map { |order| order_row(order) }
    render inertia: "allocations/index", props: {
      orders: orders,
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

  # 引当の取り消し（引当済みの注文を未出荷に戻す）
  def release
    order = Order.find(params[:id])
    OrderAllocator.new(order).release!
    store_result(allocated: [], failed: [], notice: "#{order.order_number} の引当を取り消しました")
  rescue OrderAllocator::InvalidStatus => e
    store_result(allocated: [], failed: [ { order_number: order&.order_number, reason: e.message } ])
  ensure
    redirect_to allocations_path
  end

  private

  def store_result(allocated:, failed:, notice: nil)
    session[:allocation_result] = { allocated: allocated, failed: failed, notice: notice }
  end

  def order_row(order)
    lines = order.order_lines
    base = {
      id: order.id,
      order_number: order.order_number,
      product_label: order.product_summary_label,
      quantity: order.total_quantity,
      recipient_name: order.recipient_name,
      delivery_date: order.delivery_date&.iso8601,
      status: order.status,
      status_label: order.status_label
    }
    if order.status == "pending"
      plans = OrderAllocator.new(order).plans
      available = plans.sum { |plan| plan[:total_available] }
      base.merge(total_available: available, sufficient: plans.all? { |plan| plan[:sufficient] },
                 slip_number: nil, lines: [])
    else
      base.merge(total_available: nil, sufficient: false, slip_number: order.slip_number,
                 lines: allocation_lines(order))
    end
  end

  def allocation_lines(order)
    order.allocations.ordered.map { |alloc|
      serializer = AllocationSerializer.new(alloc)
      {
        product_label: serializer.product_label,
        location_label: serializer.location_label,
        shelf_label: serializer.shelf_label,
        quantity: alloc.quantity
      }
    }
  end
end
