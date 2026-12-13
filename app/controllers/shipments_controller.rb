# frozen_string_literal: true

# 出庫登録は箱（伝票）単位で行う
class ShipmentsController < ApplicationController
  def index
    # summary が使う注文の明細・商品・倉庫まで一括で読み込み、箱ごとのクエリを防ぐ
    waiting = ShipmentBox.where(status: "packed").ordered
              .includes(:shipment_return, :allocations,
                        items: { allocation: [ { stock: :product }, { order_line: :order } ] },
                        order: [ :warehouse, { order_lines: :product } ])
              .order("orders.delivery_date", :id)
              .joins(:order).map { |box| summary(box) }
    # 出庫済みに加えて返品済みの箱も同じ一覧に出す（返品バッジで区別する）
    shipped = ShipmentBox.where(status: %w[shipped returned])
              .includes(:shipment_return, :allocations,
                        items: { allocation: [ { stock: :product }, { order_line: :order } ] },
                        order: [ :warehouse, { order_lines: :product } ])
              .order(shipped_at: :desc).limit(20).map { |box| summary(box) }
    render inertia: "shipments/index", props: { waiting: waiting, shipped: shipped }
  end

  def show
    box = ShipmentBox.find(params[:id])
    unless box.status == "packed"
      return redirect_to shipments_path, inertia: { errors: { base: "この箱は出庫済みです" } }
    end

    render inertia: "orders/shipment", props: { shipment: detail(box) }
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

  private

  def summary(box)
    order = box.order
    order_fields = OrderSerializer.new(order).base.slice(
      :order_number, :recipient_name, :delivery_date, :carrier_label
    )
    {
      id: box.id,
      order_id: order.id,
      # まとめ出荷の箱では同梱注文の注文番号をすべて併記する
      order_numbers_label: box.order_numbers.join("、"),
      slip_number: box.slip_number,
      delivery_type_label: box.delivery_type_label,
      # 危険物・割れ物を含む箱はバッジで分かるようにする
      handling_labels: box.handling_labels,
      **order_fields,
      total_quantity: box.total_quantity,
      inspected_count: box.inspected_allocations_count,
      total_count: box.allocations.size,
      ready: box.ready_to_ship?,
      # 返品済みの箱はバッジを出し、登録導線を隠す
      returned: box.returned?,
      # 追跡リンクは出庫済み・返品済みの箱だけに出す（伝票番号で業者の問い合わせページを検索する）
      tracking_url: box.status == "packed" ? nil : Shipping::CarrierTracking.url_for(order.effective_carrier, box.slip_number)
    }
  end

  def detail(box)
    lines = BoxLinesSerializer.new(box).lines { |item, alloc, serializer|
      {
        product_label: serializer.product_label,
        stock_before: alloc.stock.quantity,
        stock_after: alloc.stock.quantity - item.quantity,
        inspected: serializer.inspected
      }
    }
    summary(box).merge(lines: lines)
  end
end
