# frozen_string_literal: true

# 出庫登録は箱（伝票）単位で行う
class ShipmentsController < ApplicationController
  # 一覧下部に出す出荷済み・返品済みの件数（画面文言にも同じ値を渡す）
  RECENT_SHIPPED_LIMIT = 20

  def index
    # summary が使う注文の明細・商品・倉庫まで一括で読み込み、箱ごとのクエリを防ぐ
    # 出庫待ちもページングする（配送予定日の早い順に1ページ20件）。
    # 一括出庫の選択はページを跨いで保持され、対象は選択した箱のみ
    waiting_scope = ShipmentBox.packed.ordered
                    .includes(:shipment_return, :allocations,
                              items: { allocation: [ { stock: { product_variant: :product } }, { order_line: :order } ] },
                              order: [ :warehouse, { order_lines: { product_variant: :product } } ])
                    .order("orders.delivery_date", :id)
                    .joins(:order)
    page_waiting, pagination = paginate(waiting_scope)
    waiting = page_waiting.map { |box| ShipmentBoxSerializer.new(box).summary }
    # 出庫済みに加えて返品済みの箱も同じ一覧に出す（返品バッジで区別する）
    shipped = ShipmentBox.shipped_or_returned
              .includes(:shipment_return, :allocations,
                        items: { allocation: [ { stock: { product_variant: :product } }, { order_line: :order } ] },
                        order: [ :warehouse, { order_lines: { product_variant: :product } } ])
              .order(shipped_at: :desc).limit(RECENT_SHIPPED_LIMIT).map { |box| ShipmentBoxSerializer.new(box).summary }
    render inertia: "shipments/index",
           props: { waiting: waiting, pagination: pagination, shipped: shipped,
                    recent_shipped_limit: RECENT_SHIPPED_LIMIT }
  end

  def show
    box = ShipmentBox.find(params[:id])
    unless box.packed?
      return redirect_to shipments_path, inertia: { errors: { base: "この箱は出庫済みです" } }
    end

    render inertia: "orders/shipment", props: { shipment: ShipmentBoxSerializer.new(box).detail }
  end

  def create
    box = ShipmentBox.find(params[:id])
    Shipping::BoxShipper.new(box).call
    redirect_to shipments_path
  rescue Shipping::BoxShipper::Error => e
    redirect_to shipment_shipment_box_path(box), inertia: { errors: { base: e.message } }
  end

  # 一括出庫（バッチ化: バッチ履歴を作ってワーカに渡し、バッチ管理画面で進捗を見る）
  def bulk_ship
    ids = Array(params[:box_ids]).map(&:to_i)
    batch = BatchStarter.call(
      kind: "bulk_shipping", job: BulkShippingJob,
      total_count: ids.size,
      input: { box_ids: ids }
    )
    redirect_to batch_run_path(batch), notice: "一括出庫をバッチで開始しました"
  end
end
