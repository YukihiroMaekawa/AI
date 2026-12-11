# frozen_string_literal: true

# 箱割り: 引当済み注文の引当を「箱」（伝票単位）に振り分ける。
# ルール:
# - 配送種別ごとに分ける（通常／メール便／クール便は別伝票）。両フラグが付く商品はない前提
# - 危険物は通常品と同梱せず、危険物同士だけで箱を作る（配送種別とは別の分離軸。
#   分離の単位は packing_group が正）。割れ物は同梱ルールに影響しない（伝票表示のみ）
# - 箱の容量は BoxCapacity::CAPACITY（容積率の合計）
# - 詰める順番は容積率の大きい順（同率はロケーション・棚の若い順）。
#   今の箱の残り容量に収まる中で一番大きいものを詰め続け、
#   入るものが無くなったら次の箱にする（best-fit decreasing）
# - 容積率が未設定の商品は容積を消費しない（0として最後尾に回し、同じ種別の箱に同梱する）
# - 1つの引当が複数箱に分かれることもある（箱の中身は ShipmentBoxItem が数量を持つ）
# - 箱の中ではロケ棚が混ざってよい
# - 1回の実行でできた箱は同じ箱割り番号（PackingRun）に属する
# - 同一出荷先のまとめ出荷: 複数注文を渡すと、注文は分けたまま箱だけ共通にして
#   全注文の引当をまとめて詰める。箱の order_id には代表注文（最も小さい注文ID）を
#   入れ、伝票番号も代表注文で採番する。同一判定は consolidation_key が正（SSoT）で、
#   一括箱割り（BoxPackingJob）が対象注文をグループ化して渡す。
#   個別箱割りは1注文だけを渡すため、他注文を巻き込まない
class BoxPacker
  class InvalidStatus < StandardError; end
  class AlreadyShipped < StandardError; end

  # 箱を分ける単位（SSoT）: [配送種別, 危険物か]。
  # 伝票番号の枝番はこの順に振る（配送種別ごとに、通常品の箱→危険物の箱）
  GROUP_ORDER = %w[normal mail cool].product([ false, true ]).freeze

  # 商品が属する箱分けグループ。危険物は通常品と同梱しないため、
  # 配送種別が同じでも危険物の有無で箱を分ける
  def self.packing_group(product)
    [ product.delivery_type, product.hazardous ]
  end

  # 同一出荷先の判定キー（SSoT）: 宛名・住所・配送予定日・配送業者・出荷元倉庫。
  # 配送業者は未指定（既定値扱い）と明示指定を同じとみなすため実効値で比べる
  def self.consolidation_key(order)
    [ order.recipient_name, order.recipient_address, order.delivery_date,
      order.effective_carrier, order.warehouse_id ]
  end

  # 注文の集まりを同一出荷先ごとにグループ化する（一括箱割り用）。
  # グループ内の注文は注文ID順に並べる（先頭が代表注文になる）
  def self.consolidation_groups(orders)
    orders.group_by { |order| consolidation_key(order) }
          .values
          .map { |group| group.sort_by(&:id) }
  end

  # order_or_orders: 個別箱割りは1注文、まとめ出荷は同一出荷先の注文の配列
  def initialize(order_or_orders)
    @orders = Array(order_or_orders).sort_by(&:id)
    @order = @orders.first # 代表注文（最も小さい注文ID）
  end

  # packing_run を渡すとその箱割り番号で箱を作る（一括箱割り用）。
  # 渡さなければ新規に採番する（個別箱割り用）。
  # 戻り値は箱割りした注文の配列（注文ID順）
  def pack!(packing_run: nil)
    unless @orders.all?(&:allocated?)
      raise InvalidStatus, "引当済みの注文のみ箱割りできます"
    end

    run = nil
    Order.transaction do
      run = packing_run || PackingRun.create!
      pack_boxes(run, packed_on: Time.zone.today)
      @orders.each { |order| order.update!(status: "packed") }
    end
    @orders.each do |order|
      WebhookDispatcher.dispatch_event("packing.completed", order, packing_run: run)
    end
    @orders
  end

  # 箱割りを取り消して引当済みに戻す（出庫済み・返品済みの箱がある場合は不可）。
  # まとめ出荷の箱が含まれる場合は、同梱した全注文の箱をまとめて消し、
  # 全注文を引当済みに戻す（1注文だけ戻すと共通箱の中身が壊れるため）。
  # 伝票出力済みでも取り消しできる（exported_at はガードにしない）。
  # 箱が1つも残らなくなった箱割り番号（PackingRun）は削除する（番号は欠番になる）。
  # 戻り値は引当済みに戻した注文の配列（注文ID順）
  def unpack!
    raise InvalidStatus, "箱割り済みの注文のみ取り消せます" unless @order.packed?

    orders, boxes = consolidated_orders_and_boxes
    if boxes.any? { |box| %w[shipped returned].include?(box.status) }
      raise AlreadyShipped, "出庫済みの箱があるため箱割りを取り消せません"
    end

    Order.transaction do
      run_ids = boxes.map(&:packing_run_id).uniq
      boxes.each(&:destroy!)
      orders.each { |order| order.update!(status: "allocated") }
      PackingRun.where(id: run_ids).find_each do |run|
        run.destroy! if run.shipment_boxes.empty?
      end
    end
    orders.each do |order|
      WebhookDispatcher.dispatch_event("packing.released", order)
    end
    orders
  end

  private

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

  # 箱分けグループ（配送種別×危険物）の順に箱を作る。
  # 枝番（sequence）はグループをまたいで通し番号にする。
  # まとめ出荷では全注文の引当を1つの詰め込み単位として扱う
  def pack_boxes(run, packed_on:)
    sequence = 0
    grouped = allocations.group_by { |alloc| self.class.packing_group(alloc.stock.product) }
    GROUP_ORDER.each do |(type, hazardous)|
      group_allocations = grouped[[ type, hazardous ]]
      next if group_allocations.blank?

      fill_boxes(group_allocations).each do |box_items|
        sequence += 1
        create_box(run, type, sequence, box_items, packed_on)
      end
    end
  end

  # 対象注文すべての引当（ロケーション・棚の若い順）。
  # 同率時の詰め順が実行ごとに変わらないよう、注文ID・引当IDで順序を確定させる
  def allocations
    Allocation.joins(:order_line)
              .where(order_lines: { order_id: @orders.map(&:id) })
              .ordered
              .order("order_lines.order_id", "allocations.id")
  end

  def create_box(run, type, sequence, box_items, packed_on)
    box = ShipmentBox.create!(
      order: @order,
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

  # 容積率の大きい順（同率はロケ・棚の若い順、未設定は最後尾）に並べ、
  # 箱ごとに「残り容量に収まる中で一番大きいもの」を詰め続けていく。
  # 数量のある引当は、選ばれた時点で入るだけまとめて詰める
  # （1個ずつ選んでも、同じ容積率が収まる間は同じ引当が選ばれ続けるため結果は同じ）。
  # [{ allocation:, quantity: }, ...] の配列（=箱）の配列を返す
  def fill_boxes(allocations)
    entries = allocations.each_with_index.map do |allocation, index|
      shelf = allocation.stock.shelf
      { allocation: allocation, index: index,
        rate: BoxCapacity.per_unit(allocation.stock.product.volume_rate),
        location_code: shelf.location.code, shelf_code: shelf.code,
        remaining: allocation.quantity }
    end
    entries.sort_by! do |entry|
      [ -entry[:rate], entry[:location_code], entry[:shelf_code], entry[:index] ]
    end

    boxes = []
    while entries.any? { |entry| entry[:remaining].positive? }
      boxes << fill_box(entries)
    end
    boxes
  end

  # 1箱分を詰める。残り容量に収まる一番大きい引当を繰り返し選ぶ。
  # 容積率未設定（rate 0）は容量を消費しないため、入るものが他に無くなった時点で同梱される
  def fill_box(entries)
    items = []
    used = 0
    while (entry = entries.find { |e| e[:remaining].positive? && e[:rate] <= BoxCapacity::CAPACITY - used })
      take = take_quantity(entry, used)
      items << { allocation: entry[:allocation], quantity: take }
      used += entry[:rate] * take
      entry[:remaining] -= take
    end
    items
  end

  # この箱に入れる個数。容積率未設定（rate 0）の商品は残り全部を同梱する
  def take_quantity(entry, used)
    return entry[:remaining] if entry[:rate].zero?

    [ entry[:remaining], (BoxCapacity::CAPACITY - used) / entry[:rate] ].min
  end
end
