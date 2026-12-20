# frozen_string_literal: true

# 箱割り画面（業務メニュー）。引当済み注文の箱割りと、箱割り済み注文の確認を行う。
class PackingListController < ApplicationController
  def index
    # 箱とその明細、倉庫ラベルまで一括で読み込み、注文・箱ごとのクエリ（N+1）を
    # 発生させない（箱の items は件数と合計個数の算出に使う）
    # 一部出荷済みも残りの箱を確認できるよう一覧に残す（箱割り取消は出せない）
    # 業務リストもページングする（配送予定日の早い順に1ページ20件）。
    # 一括箱割りの選択はページを跨いで保持され、対象は選択した注文のみ
    scope = Order.where(status: %w[allocated packed partially_shipped]).with_inventory_lines
            .includes(:customer, :warehouse,
                      order_lines: { product_variant: [ :product, :product_registry ] },
                      shipment_boxes: {
                        items: { allocation: { order_line: :order } },
                        inserts: {}
                      })
            .in_delivery_order
    page_orders, pagination = paginate(scope)
    orders = page_orders.map { |order| order_row(order) }
    render inertia: "packings/index", props: {
      orders: orders,
      pagination: pagination,
      result: session.delete(:packing_result)
    }
  end

  # 個別箱割り（1件だけその場で箱割りする）
  def pack
    order = Order.find(params[:id])
    Shipping::BoxPacker.new(order).call
    store_result(packed: [ order.order_number ], failed: [])
  rescue Shipping::BoxPacker::InvalidStatus => e
    store_result(packed: [], failed: [ { order_number: order&.order_number, reason: e.message } ])
  ensure
    redirect_to packings_path
  end

  # 箱割り取消（引当済みに戻す）
  def unpack
    order = Order.find(params[:id])
    # まとめ出荷の箱では同梱注文も一緒に引当済みへ戻るため、戻した注文をすべて知らせる
    unpacked = Shipping::BoxUnpacker.new(order).call
    redirect_to packings_path,
                notice: "#{unpacked.map(&:order_number).join('、')} の箱割りを取り消しました"
  rescue Shipping::BoxPacker::InvalidStatus, Shipping::BoxPacker::AlreadyShipped => e
    redirect_to packings_path, inertia: { errors: { base: e.message } }
  end

  # 一括箱割り（バッチ化: バッチ履歴を作ってワーカに渡し、バッチ管理画面で進捗を見る）
  def bulk_pack
    ids = Array(params[:order_ids]).map(&:to_i)
    batch = BatchStarter.call(
      kind: "box_packing", job: BoxPackingJob,
      input: { order_ids: ids }
    )
    redirect_to batch_run_path(batch), notice: "一括箱割りをバッチで開始しました"
  end

  private

  def store_result(packed:, failed:)
    session[:packing_result] = { packed: packed, failed: failed }
  end

  def order_row(order)
    base = OrderSerializer.new(order).base
    # 箱割り取消の可否はサーバー側で判定する（判定の正は Order#unpackable?）
    base = base.merge(unpackable: order.unpackable?)
    return base.merge(boxes: []) unless order.boxed?

    base.merge(boxes: order.shipment_boxes.map { |box| ShipmentBoxSerializer.new(box).packing_row })
  end
end
