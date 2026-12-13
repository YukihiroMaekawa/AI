# frozen_string_literal: true

# 箱割り画面（業務メニュー）。引当済み注文の箱割りと、箱割り済み注文の確認を行う。
class PackingListController < ApplicationController
  def index
    # 箱とその明細、倉庫ラベルまで一括で読み込み、注文・箱ごとのクエリ（N+1）を
    # 発生させない（箱の items は件数と合計個数の算出に使う）
    # 一部出荷済みも残りの箱を確認できるよう一覧に残す（箱割り取消は出せない）
    orders = Order.where(status: %w[allocated packed partially_shipped])
             .includes(:customer, :warehouse, order_lines: :product,
                       shipment_boxes: { items: { allocation: { order_line: :order } } })
             .in_delivery_order.map { |order| order_row(order) }
    render inertia: "packings/index", props: {
      orders: orders,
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
      total_count: ids.size,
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
    # 箱割り取消の可否はサーバー側で判定する（一部出荷済み・出庫済みの箱がある場合は不可）
    base = base.merge(
      unpackable: order.packed? &&
                  order.shipment_boxes.none? { |box| box.shipped? || box.returned? }
    )
    if order.boxed?
      base.merge(boxes: order.shipment_boxes.map { |box|
        { id: box.id, slip_number: box.slip_number, delivery_type_label: box.delivery_type_label,
          status_label: box.status_label, shipped: box.shipped?, returned: box.returned?,
          items_count: box.items.size, total_quantity: box.total_quantity,
          order_numbers: box.order_numbers, consolidated: box.consolidated? }
      })
    else
      base.merge(boxes: [])
    end
  end
end
