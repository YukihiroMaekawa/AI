# frozen_string_literal: true

# 箱割り: 引当済み注文の引当を「箱」（伝票単位）に振り分ける。
# ルール:
# - 配送種別ごとに分ける（通常／メール便／クール便は別伝票）。両フラグが付く商品はない前提
# - 箱の容量は BoxCapacity::CAPACITY（容積率の合計）。溢れる場合は次の箱にする
# - 容積率が未設定の商品は容積を消費しない（同じ種別の箱に同梱する）
# - 1つの引当が複数箱に分かれることもある（箱の中身は ShipmentBoxItem が数量を持つ）
# - 箱の中ではロケ棚が混ざってよい
# - 1回の実行でできた箱は同じ箱割り番号（PackingRun）に属する
class BoxPacker
  class InvalidStatus < StandardError; end
  class AlreadyShipped < StandardError; end

  # 伝票番号の枝番はこの順に振る
  GROUP_ORDER = %w[normal mail cool].freeze

  def initialize(order)
    @order = order
  end

  # packing_run を渡すとその箱割り番号で箱を作る（一括箱割り用）。
  # 渡さなければ新規に採番する（個別箱割り用）。
  def pack!(packing_run: nil)
    raise InvalidStatus, "引当済みの注文のみ箱割りできます" unless @order.allocated?

    run = nil
    Order.transaction do
      run = packing_run || PackingRun.create!
      pack_boxes(run, packed_on: Time.zone.today)
      @order.update!(status: "packed")
    end
    WebhookDispatcher.dispatch_event("packing.completed", @order, packing_run: run)
    @order
  end

  # 箱割りを取り消して引当済みに戻す（出庫済み・返品済みの箱がある場合は不可）。
  # 伝票出力済みでも取り消しできる（exported_at はガードにしない）。
  # 箱が1つも残らなくなった箱割り番号（PackingRun）は削除する（番号は欠番になる）。
  def unpack!
    raise InvalidStatus, "箱割り済みの注文のみ取り消せます" unless @order.packed?
    if @order.any_box_shipped_or_returned?
      raise AlreadyShipped, "出庫済みの箱があるため箱割りを取り消せません"
    end

    Order.transaction do
      run_ids = ShipmentBox.where(order_id: @order.id).distinct.pluck(:packing_run_id)
      @order.shipment_boxes.destroy_all
      @order.update!(status: "allocated")
      PackingRun.where(id: run_ids).find_each do |run|
        run.destroy! if run.shipment_boxes.empty?
      end
    end
    WebhookDispatcher.dispatch_event("packing.released", @order)
    @order
  end

  private

  # 配送種別の順に箱を作る。枝番（sequence）は種別をまたいで通し番号にする
  def pack_boxes(run, packed_on:)
    sequence = 0
    grouped = @order.allocations.ordered.group_by { |alloc| alloc.stock.product.delivery_type }
    GROUP_ORDER.each do |type|
      allocations = grouped[type]
      next if allocations.blank?

      fill_boxes(allocations).each do |box_items|
        sequence += 1
        create_box(run, type, sequence, box_items, packed_on)
      end
    end
  end

  def create_box(run, type, sequence, box_items, packed_on)
    box = @order.shipment_boxes.create!(
      sequence: sequence,
      delivery_type: type,
      slip_number: SlipNumber.for_box(@order, sequence, on: packed_on),
      status: "packed",
      packing_run: run
    )
    box_items.each do |item|
      allocation = item[:allocation]
      box.items.create!(
        allocation: allocation,
        quantity: item[:quantity],
        # 返品の在庫戻しで元の棚・ロットへ戻せるよう、引当元を記録する
        source_shelf: allocation.stock.shelf,
        source_expiry_date: allocation.stock.expiry_date
      )
    end
    box
  end

  # 引当の並び順（ロケ・棚の若い順）のまま、箱の容量に詰めていく。
  # [{ allocation:, quantity: }, ...] の配列（=箱）の配列を返す
  def fill_boxes(allocations)
    boxes = []
    allocations.each do |allocation|
      rate = BoxCapacity.per_unit(allocation.stock.product.volume_rate)
      remaining = allocation.quantity
      while remaining.positive?
        box = current_box(boxes, rate)
        take = take_quantity(box, rate, remaining)
        box[:items] << { allocation: allocation, quantity: take }
        box[:used] += rate * take
        remaining -= take
      end
    end
    boxes.map { |box| box[:items] }
  end

  # 詰め込み中の最後の箱を返す。まだ無い場合と、次の1個で容量を超える場合は新しい箱にする
  def current_box(boxes, rate)
    box = boxes.last
    return box if box && !(rate.positive? && box[:used] + rate > BoxCapacity::CAPACITY)

    new_box = { items: [], used: 0 }
    boxes << new_box
    new_box
  end

  # この箱に入れる個数。容積率未設定（rate 0）の商品は残り全部を同梱する
  def take_quantity(box, rate, remaining)
    return remaining if rate.zero?

    [ remaining, (BoxCapacity::CAPACITY - box[:used]) / rate ].min
  end
end
