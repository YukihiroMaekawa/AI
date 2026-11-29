# frozen_string_literal: true

# 在庫引当メニューのトップ。未出荷と引当済みの注文を1つの一覧にまとめ、
# 未出荷はこの画面から個別・一括で引当でき、引当済みは引き当てた
# ロケーション・棚を一覧に出す。
class AllocationListController < ApplicationController
  def index
    warehouse = selected_warehouse
    records = Order.where(status: %w[pending allocated]).includes(order_lines: :product)
              .order(:delivery_date, :id).to_a
    # 未出荷分の引当可能数・充足可否は在庫をまとめて読む一覧用集計で出す
    summaries = OrderAllocator.availability_summaries(records.select(&:pending?), warehouse: warehouse)
    orders = records.map { |order| order_row(order, summaries[order.id]) }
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
    batch = BatchStarter.start!(
      kind: "bulk_allocation", job: BulkAllocationJob,
      total_count: ids.size,
      input: { order_ids: ids, warehouse_id: selected_warehouse&.id }
    )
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

  def order_row(order, summary)
    base = OrderSerializer.new(order).base
    if order.pending?
      base.merge(total_available: summary[:total_available], sufficient: summary[:sufficient],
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
