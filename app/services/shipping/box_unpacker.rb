# frozen_string_literal: true

# 箱割り取消: 箱を消して注文を引当済みに戻す（出庫済み・返品済みの箱がある場合は不可）。
# まとめ出荷の箱が含まれる場合は、同梱した全注文の箱をまとめて消し、
# 全注文を引当済みに戻す（1注文だけ戻すと共通箱の中身が壊れるため）。
# 伝票出力済みでも取り消しできる（exported_at はガードにしない）。
# 箱が1つも残らなくなった箱割り番号（PackingRun）は削除する（番号は欠番になる）。
class Shipping::BoxUnpacker
  # order_or_orders: 個別箱割りは1注文、まとめ出荷は同一出荷先の注文の配列
  def initialize(order_or_orders)
    @orders = Array(order_or_orders).sort_by(&:id)
    @order = @orders.first # 代表注文（最も小さい注文ID）
  end

  # 戻り値は引当済みに戻した注文の配列（注文ID順）
  def call
    orders, boxes = consolidated_orders_and_boxes
    # 箱が無い注文（箱割り前）は閉包が空になるため、代表注文で状態判定する
    orders = [ @order ] if orders.empty?
    Order.transaction do
      destroy_boxes!(orders, boxes)
      orders.each do |order|
        Webhooks::Dispatcher.dispatch_event("packing.released", order)
      end
    end
    orders
  end

  private

  # 一部出荷済みは出庫済みの箱がある状態なので、取消不可の理由を明示する。
  # 判定はロック後に読み直した代表注文で行う
  def ensure_unpackable_status!(order)
    if order.partially_shipped?
      raise Shipping::BoxPacker::AlreadyShipped, "出庫済みの箱があるため箱割りを取り消せません"
    end
    raise Shipping::BoxPacker::InvalidStatus, "箱割り済みの注文のみ取り消せます" unless order.packed?
  end

  def ensure_no_shipped_boxes!(boxes)
    return unless boxes.any?(&:shipped_or_returned?)

    raise Shipping::BoxPacker::AlreadyShipped, "出庫済みの箱があるため箱割りを取り消せません"
  end

  # 箱を消して注文を引当済みに戻し、空になった箱割り番号を削除する。
  # 状態確認は注文・箱の行をロックしてから行う。ロック前の確認だけだと、
  # 同時取消や出庫との重なりで、両方ともチェックを通ってしまう。
  # ロック順は注文（ID順）→箱（ID順）で、出庫・返品登録と統一する
  def destroy_boxes!(orders, boxes)
    Order.transaction do
      orders.each(&:lock!)
      locked_boxes = ShipmentBox.where(id: boxes.map(&:id)).order(:id).lock.to_a
      if locked_boxes.size != boxes.size
        raise Shipping::BoxPacker::InvalidStatus, "箱割り済みの注文のみ取り消せます"
      end

      ensure_unpackable_status!(orders.find { |order| order.id == @order.id } || orders.first)
      ensure_no_shipped_boxes!(locked_boxes)
      run_ids = locked_boxes.map(&:packing_run_id).uniq
      locked_boxes.each(&:destroy!)
      orders.each { |order| order.update!(status: "allocated") }
      PackingRun.where(id: run_ids).find_each do |run|
        run.destroy! if run.shipment_boxes.empty?
      end
    end
  end

  # 取消対象の注文と箱を、まとめ出荷の同梱関係を辿って閉包で求める。
  # 同梱注文が別の箱（その注文だけの配送種別の箱など）を持つ場合も、
  # その箱と注文をすべて含める（注文単位で箱割り状態を揃えるため）
  def consolidated_orders_and_boxes
    order_ids = @orders.map(&:id)
    loop do
      boxes = boxes_of_orders(order_ids)
      member_ids = boxes.flat_map { |box| box.member_orders.map(&:id) }.uniq
      break [ Order.where(id: order_ids).order(:id).to_a, boxes ] if member_ids.sort == order_ids.sort

      order_ids = member_ids
    end
  end

  # 注文の商品が入っている箱と、代表注文として紐づく箱の和集合
  def boxes_of_orders(order_ids)
    containing_ids = ShipmentBox.joins(items: { allocation: :order_line })
                                .where(order_lines: { order_id: order_ids }).distinct.ids
    ShipmentBox.where(id: containing_ids)
               .or(ShipmentBox.where(order_id: order_ids))
               .includes(items: { allocation: { order_line: :order } })
               .order(:id).to_a
  end
end
