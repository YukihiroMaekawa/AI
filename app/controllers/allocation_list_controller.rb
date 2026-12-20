# frozen_string_literal: true

# 在庫引当メニューのトップ。未出荷と引当済みの注文を1つの一覧にまとめ、
# 未出荷はこの画面から個別・一括で引当でき、引当済みは引き当てた
# ロケーション・棚を一覧に出す。
class AllocationListController < ApplicationController
  include WarehouseSelection

  def index
    warehouse = selected_warehouse
    # 引当済み行の明細（引当→在庫→商品・棚→ロケーション）と倉庫ラベルまで
    # 一括で読み込み、注文ごとのクエリ（N+1）を発生させない
    # 業務リストもページングする（配送予定日の早い順に1ページ20件）。
    # 一括引当の選択はページを跨いで保持され、対象は選択した注文のみ
    scope = Order.where(status: %w[pending allocated]).with_inventory_lines
            .includes(:customer, :warehouse,
                      order_lines: { product_variant: [ :product, :product_registry ] },
                      allocations: { stock: [ { product_variant: [ :product, :product_registry ] }, { shelf: :location } ] })
            .in_delivery_order
    page_records, pagination = paginate(scope)
    records = page_records.to_a
    # 未出荷分の引当可能数・充足可否は在庫をまとめて読む一覧用集計で出す
    summaries = Orders::AllocationAvailability.summaries(records.select(&:pending?), warehouse: warehouse)
    orders = records.map { |order| order_row(order, summaries[order.id]) }
    render inertia: "allocations/index", props: {
      orders: orders,
      pagination: pagination,
      result: session.delete(:allocation_result),
      warehouses: Warehouse.labeled_options,
      warehouse_id: warehouse&.id
    }
  end

  # 個別引当（選択中の倉庫から1件だけその場で引当する）
  def allocate
    order = Order.find(params[:id])
    Orders::OrderAllocator::Allocate.new(order, warehouse: selected_warehouse).call
    store_result(allocated: [ order.order_number ], failed: [])
  rescue Orders::OrderAllocator::InsufficientStock, Orders::OrderAllocator::InvalidStatus,
         Orders::OrderAllocator::WarehouseRequired => e
    store_result(allocated: [], failed: [ { order_number: order&.order_number, reason: e.message } ])
  ensure
    redirect_to allocations_path
  end

  # 一括引当（バッチ化: バッチ履歴を作ってワーカに渡し、バッチ管理画面で進捗を見る）
  def bulk_allocate
    ids = Array(params[:order_ids]).map(&:to_i)
    batch = BatchStarter.call(
      kind: "bulk_allocation", job: BulkAllocationJob,
      input: { order_ids: ids, warehouse_id: selected_warehouse&.id }
    )
    redirect_to batch_run_path(batch), notice: "一括引当をバッチで開始しました"
  end

  # 引当の取り消し（引当済みの注文を未出荷に戻す）
  def release
    order = Order.find(params[:id])
    Orders::OrderAllocator::Release.new(order).call
    store_result(allocated: [], failed: [], notice: "#{order.order_number} の引当を取り消しました")
  rescue Orders::OrderAllocator::InvalidStatus => e
    store_result(allocated: [], failed: [ { order_number: order&.order_number, reason: e.message } ])
  ensure
    redirect_to allocations_path
  end

  private

  def store_result(allocated:, failed:, notice: nil)
    session[:allocation_result] = { allocated: allocated, failed: failed, notice: notice }
  end

  def order_row(order, summary)
    base = OrderSerializer.new(order).base
    if order.pending?
      return base.merge(total_available: summary[:total_available], sufficient: summary[:sufficient],
                        allocatable: summary[:sufficient], lines: [])
    end

    base.merge(total_available: nil, sufficient: false, allocatable: false,
               lines: allocation_lines(order))
  end

  def allocation_lines(order)
    # 表示順は Allocation.ordered と同じ（ロケーション・棚コードの若い順、同順は id 順）。
    # allocations は index で一括読み込み済みのため、並び替えはメモリ上で行う
    order.allocations
         .sort_by { |alloc| [ alloc.stock.shelf.location.code, alloc.stock.shelf.code, alloc.id ] }
         .map { |alloc|
           serializer = AllocationSerializer.new(alloc)
           serializer.base.merge(product_label: serializer.product_label)
         }
  end
end
