# frozen_string_literal: true

# 箱割り画面（業務メニュー）。引当済み注文の箱割りと、箱割り済み注文の確認を行う。
class PackingListController < ApplicationController
  def index
    orders = Order.where(status: %w[allocated packed]).includes(order_lines: :product)
             .order(:delivery_date, :id).map { |order| order_row(order) }
    render inertia: "packings/index", props: {
      orders: orders,
      result: session.delete(:packing_result)
    }
  end

  # 個別箱割り（1件だけその場で箱割りする）
  def pack
    order = Order.find(params[:id])
    BoxPacker.new(order).pack!
    store_result(packed: [ order.order_number ], failed: [])
  rescue BoxPacker::InvalidStatus => e
    store_result(packed: [], failed: [ { order_number: order&.order_number, reason: e.message } ])
  ensure
    redirect_to packings_path
  end

  # 箱割り取消（引当済みに戻す）
  def unpack
    order = Order.find(params[:id])
    BoxPacker.new(order).unpack!
    redirect_to packings_path, notice: "#{order.order_number} の箱割りを取り消しました"
  rescue BoxPacker::InvalidStatus, BoxPacker::AlreadyShipped => e
    redirect_to packings_path, inertia: { errors: { base: e.message } }
  end

  # 一括箱割り（バッチ化: バッチ履歴を作ってワーカに渡し、バッチ管理画面で進捗を見る）
  def bulk_pack
    ids = Array(params[:order_ids]).map(&:to_i)
    batch = BatchRun.create!(
      kind: "box_packing",
      total_count: ids.size,
      input: { order_ids: ids }
    )
    BoxPackingJob.perform_later(batch.id)
    redirect_to batch_run_path(batch), notice: "一括箱割りをバッチで開始しました"
  end

  private

  def store_result(packed:, failed:)
    session[:packing_result] = { packed: packed, failed: failed }
  end

  def order_row(order)
    base = {
      id: order.id,
      order_number: order.order_number,
      product_label: order.product_summary_label,
      quantity: order.total_quantity,
      recipient_name: order.recipient_name,
      delivery_date: order.delivery_date&.iso8601,
      status: order.status,
      status_label: order.status_label,
      slip_number: order.slip_number
    }
    if order.packed?
      base.merge(boxes: order.shipment_boxes.map { |box|
        { id: box.id, slip_number: box.slip_number, delivery_type_label: box.delivery_type_label,
          status_label: box.status_label, shipped: box.shipped?,
          items_count: box.items.size, total_quantity: box.items.sum(&:quantity) }
      })
    else
      base.merge(boxes: [])
    end
  end
end
