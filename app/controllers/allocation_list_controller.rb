# frozen_string_literal: true

# 在庫引当メニューのトップ。未出荷と引当済みの注文を1つの一覧にまとめ、
# 未出荷はこの画面から個別・一括で引当でき、引当済みは引き当てた
# ロケーション・棚を一覧に出す。
class AllocationListController < ApplicationController
  def index
    warehouse = selected_warehouse
    orders = Order.where(status: %w[pending allocated]).includes(order_lines: :product)
             .order(:delivery_date, :id).map { |order| order_row(order, warehouse) }
    render inertia: "allocations/index", props: {
      orders: orders,
      result: session.delete(:allocation_result),
      warehouses: Warehouse.labeled_options,
      warehouse_id: warehouse&.id
    }
  end

  # 個別引当（選択中の倉庫から1件だけその場で引当する）
  def allocate
    order = Order.find(params[:id])
    OrderAllocator.new(order, warehouse: selected_warehouse).allocate!
    store_result(allocated: [ order.order_number ], failed: [])
  rescue OrderAllocator::InsufficientStock, OrderAllocator::InvalidStatus,
         OrderAllocator::WarehouseRequired => e
    store_result(allocated: [], failed: [ { order_number: order&.order_number, reason: e.message } ])
  ensure
    redirect_to allocations_path
  end

  # 一括引当（バッチ化: バッチ履歴を作ってワーカに渡し、バッチ管理画面で進捗を見る）
  def bulk_allocate
    ids = Array(params[:order_ids]).map(&:to_i)
    batch = BatchRun.create!(
      kind: "bulk_allocation",
      total_count: ids.size,
      input: { order_ids: ids, warehouse_id: selected_warehouse&.id }
    )
    BulkAllocationJob.perform_later(batch.id)
    redirect_to batch_run_path(batch), notice: "一括引当をバッチで開始しました"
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

  # 引当倉庫の選択（パラメータ > 先頭の倉庫）
  def selected_warehouse
    Warehouse.find_by(id: params[:warehouse_id]) || Warehouse.ordered.first
  end

  def order_row(order, warehouse)
    lines = order.order_lines
    base = {
      id: order.id,
      order_number: order.order_number,
      product_label: order.product_summary_label,
      quantity: order.total_quantity,
      recipient_name: order.recipient_name,
      delivery_date: order.delivery_date&.iso8601,
      status: order.status,
      status_label: order.status_label,
      warehouse_label: order.warehouse&.label
    }
    if order.status == "pending"
      plans = OrderAllocator.new(order, warehouse: warehouse).plans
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
